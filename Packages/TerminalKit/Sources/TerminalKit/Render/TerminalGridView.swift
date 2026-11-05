import AppKit
import CoreKit
import os
import TerminalCore

/// The own terminal's view (ADR 0031 D6): thin glue around `TerminalGridRenderer` — a layer-backed, flipped
/// `NSView` that takes frames from a `TerminalEngine` on the display link, keeps its own copy of the rows (so
/// `draw(_:)` never takes the engine lock), invalidates only dirty rows and their neighbours, blinks the cursor and
/// re-measures the grid on zoom, theme and size changes. Not wired into a session yet (T10).
@MainActor
final class TerminalGridView: NSView {
    let engine: TerminalEngine
    let renderer: TerminalGridRenderer
    /// Called with the new grid size whenever it changes (T10 forwards it to the PTY's `TIOCSWINSZ`).
    var onGridSizeChange: ((_ columns: Int, _ rows: Int) -> Void)?
    /// The only way input bytes leave the view (keys, IME text, paste, focus reports); T10 connects it to the
    /// PTY writer. Typed text and bytes are never logged.
    var onInput: ((_ bytes: [UInt8]) -> Void)?
    /// Which Option key acts as Meta (DECISIONS 2026-11-04 Q3: left by default; T10/Settings set it).
    var optionAsMeta: OptionAsMeta = .left
    /// Whether the view's window is key. A test seam: a test host cannot make a real window key.
    var isWindowKey: @MainActor (NSWindow?) -> Bool = { $0?.isKeyWindow ?? false }
    /// Marked text, insertion point, the key being interpreted and the reported focus state.
    var input = TerminalInputState()
    /// Where `paste(_:)` reads text and `copy(_:)` writes it.
    let pasteboard: NSPasteboard
    /// T11: scrollback viewport, its rows while scrolled up, selection, mouse state, paste dialogs (`+Viewport`,
    /// `+Selection`, `+Mouse`, `+Paste`). `scrollsToBottomOnInput` is an App hook (T10 wires a Settings key).
    var viewport = TerminalViewport()
    var viewportRows: [TerminalRenderRow] = []
    var selection: TerminalSelection?
    var mouse = TerminalMouseState()
    var scrollsToBottomOnInput = true
    let pasteConfirmer: any TerminalPasteConfirming

    /// The rows as last taken from the engine, one per screen row.
    private(set) var rows: [TerminalRenderRow] = []
    private(set) var cursor = TerminalCursorPosition(row: 0, column: 0)
    /// The DECSCUSR style as of the last frame; the engine's emulator starts with the default until the first frame.
    private(set) var cursorStyle = TerminalDefaults.cursorStyle
    /// The rects invalidated by the last frame, theme or font change (read by tests).
    private(set) var lastInvalidatedRects: [CGRect] = []
    var blink = TerminalCursorBlink()
    var blinkTimer: Timer?
    let reduceMotion: @MainActor () -> Bool
    let logger: Logger
    private var fontName: String
    private var fontSize: Double
    private var reportedGrid: (columns: Int, rows: Int)?
    private let linkTarget = TerminalDisplayLinkTarget()
    private var displayLink: CADisplayLink?

    /// - Parameters:
    ///   - reduceMotion: whether Reduce Motion is on; re-read when `workspaceNotifications` posts
    ///     `accessibilityDisplayOptionsDidChangeNotification`.
    ///   - pasteboard: where `paste(_:)` reads text and `copy(_:)` writes it.
    ///   - pasteConfirmer: asks before a multi-line paste and reports one over the size cap.
    init(
        engine: TerminalEngine,
        fontName: String,
        fontSize: Double,
        theme: TerminalTheme,
        logger: Logger,
        reduceMotion: @escaping @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
        workspaceNotifications: NotificationCenter = NSWorkspace.shared.notificationCenter,
        pasteboard: NSPasteboard = .general,
        pasteConfirmer: any TerminalPasteConfirming = AlertPasteConfirmer()
    ) {
        self.engine = engine
        self.pasteboard = pasteboard
        self.pasteConfirmer = pasteConfirmer
        self.fontName = fontName
        self.fontSize = fontSize
        self.reduceMotion = reduceMotion
        self.logger = logger
        let fonts = TerminalFontResolver.fontSet(name: fontName, size: fontSize, logger: logger)
        renderer = TerminalGridRenderer(
            fonts: fonts, scale: TerminalRenderLayout.defaultBackingScale, colors: TerminalRenderColors(theme: theme)
        )
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        blink.isStyleBlinking = cursorStyle.blinking
        blink.isReduceMotionOn = reduceMotion()
        startDisplayLink()
        observeReduceMotion(workspaceNotifications)
        engine.setOnChange { [weak self] in
            Task { @MainActor in self?.outputDidArrive() }
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    override var isOpaque: Bool {
        true
    }

    override var acceptsFirstResponder: Bool {
        true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else {
            return
        }
        renderer.draw(
            rows: drawnRows, in: context, clip: dirtyRect, cursor: drawnCursor, markedText: drawnMarkedText,
            selection: selectionDrawState
        )
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        recomputeGrid()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        applyFonts()
    }

    /// The drawn cursor now, or nil when hidden (DECTCEM off, or the "off" half of a blink). With marked text it is
    /// drawn after the marked text [design choice] (the renderer clamps it to the last column).
    var cursorDrawState: TerminalCursorDrawState? {
        guard blink.isCursorDrawn else {
            return nil
        }
        let position = TerminalCursorPosition(
            row: cursor.row, column: cursor.column + TerminalTextColumns.columns(of: input.markedText)
        )
        return TerminalCursorDrawState(position: position, shape: cursorStyle.shape, isHollow: !blink.isWindowKey)
    }

    /// The display link is paused (nothing to draw). Read by tests.
    var isDisplayLinkPaused: Bool {
        displayLink?.isPaused ?? true
    }

    /// New theme colours: every row is repainted.
    func apply(theme: TerminalTheme) {
        renderer.apply(colors: TerminalRenderColors(theme: theme))
        invalidate([bounds])
    }

    /// New font or size (zoom): re-measures cells, recomputes the grid (reporting it through `onGridSizeChange` and
    /// resizing the engine) and repaints everything.
    func apply(fontName: String, size: Double) {
        self.fontName = fontName
        fontSize = size
        applyFonts()
    }

    private func applyFonts() {
        let fonts = TerminalFontResolver.fontSet(name: fontName, size: fontSize, logger: logger)
        renderer.apply(fonts: fonts, scale: window?.backingScaleFactor ?? TerminalRenderLayout.defaultBackingScale)
        recomputeGrid()
        invalidate([bounds])
    }

    /// Columns × rows that fit the bounds; reports and applies a change.
    private func recomputeGrid() {
        let metrics = renderer.metrics
        let columns = max(TerminalRenderLayout.minimumColumns, Int(bounds.width / metrics.cellWidth))
        let rows = max(TerminalRenderLayout.minimumRows, Int(bounds.height / metrics.cellHeight))
        if let reportedGrid, reportedGrid == (columns, rows) {
            return
        }
        reportedGrid = (columns, rows)
        onGridSizeChange?(columns, rows)
        engine.resize(columns: columns, rows: rows)
    }

    /// Marks `rects` for redraw and remembers them for tests.
    func invalidate(_ rects: [CGRect]) {
        lastInvalidatedRects = rects
        for rect in rects {
            setNeedsDisplay(rect)
        }
    }

    private func startDisplayLink() {
        linkTarget.view = self
        let link = displayLink(target: linkTarget, selector: #selector(TerminalDisplayLinkTarget.tick(_:)))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    /// The engine has output: wake the display link.
    func outputDidArrive() {
        displayLink?.isPaused = false
    }

    func pauseDisplayLink() {
        displayLink?.isPaused = true
    }

    /// Takes one frame, applies it and invalidates what it changed; pauses the link when it was empty.
    func renderNextFrame() {
        let (frame, lines) = engine.takeFrameAndLines()
        guard !frame.isEmpty else {
            pauseDisplayLink()
            return
        }
        apply(frame)
        followOutput(frame, lines: lines)
    }

    /// Stores the frame's rows and cursor; returns the rows whose drawing changed (before neighbours are added).
    func store(_ frame: TerminalFrame) -> IndexSet {
        var changed = IndexSet()
        if frame.renderRows.count == frame.rows, frame.redrawsEverything || rows.count != frame.rows {
            rows = frame.renderRows
            changed.insert(integersIn: 0 ..< frame.rows)
        } else {
            for renderRow in frame.renderRows where rows.indices.contains(renderRow.index) {
                rows[renderRow.index] = renderRow
                changed.insert(renderRow.index)
            }
        }
        cursor = frame.cursor
        cursorStyle = frame.cursorStyle
        blink.isStyleBlinking = frame.cursorStyle.blinking
        return changed
    }
}
