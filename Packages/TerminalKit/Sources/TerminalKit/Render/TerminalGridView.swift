import AppKit
import CoreKit
import os
import TerminalCore

/// The own terminal's view (ADR 0031 D6): thin glue around `TerminalGridRenderer` — a layer-backed, flipped
/// `NSView` that takes frames from a `TerminalEngine` on the display link, keeps its own copy of the rows (so
/// `draw(_:)` never takes the engine lock), invalidates only dirty rows and their neighbours, blinks the cursor and
/// re-measures the grid on zoom, theme and size changes. `KiteTerminalSession` (T10) wires it to a PTY.
@MainActor
final class TerminalGridView: NSView {
    let engine: TerminalEngine
    let renderer: TerminalGridRenderer
    /// Called with the new grid size whenever it changes (T10 forwards it to the PTY's `TIOCSWINSZ`). Never called
    /// for an empty frame: the grid is only computed from a non-empty one.
    var onGridSizeChange: ((_ columns: Int, _ rows: Int) -> Void)?
    /// Called on the main actor at each coalesced wake after output, before the display link takes the frame (T10
    /// reads the host changes: title, working directory).
    var onWake: (() -> Void)?
    /// Called when the effective appearance changes (light/dark), so colours resolved from the system can follow.
    var onEffectiveAppearanceChange: (() -> Void)?
    /// The clock the synchronized-output hold reads. A test seam.
    var currentTime: @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now }
    /// Mode 2026: frames are held while a program draws, at most `TerminalKitTiming.synchronizedOutputTimeout`.
    var synchronizedOutputHold = TerminalSynchronizedOutputHold()
    /// Keeps at most one main-actor wake pending, however many feeds happen.
    let wakeCoalescer: TerminalWakeCoalescer
    /// The only way input bytes leave the view (keys, IME text, paste, focus reports); T10 connects it to the
    /// PTY writer. Typed text and bytes are never logged.
    var onInput: ((_ bytes: [UInt8]) -> Void)?
    /// Which Option key acts as Meta (DECISIONS 2026-11-04 Q3: left by default; T10/Settings set it).
    var optionAsMeta: OptionAsMeta = .left
    /// Whether the view's window is key. A test seam: a test host cannot make a real window key.
    var isWindowKey: @MainActor (NSWindow?) -> Bool = { $0?.isKeyWindow ?? false }
    /// The window's backing scale (fonts, backing store). A test seam: a test cannot move a window to another screen.
    var backingScale: @MainActor (NSWindow?) -> CGFloat = {
        $0?.backingScaleFactor ?? TerminalRenderLayout.defaultBackingScale
    }

    /// Whether the window is on screen and not fully covered; the miniaturised state (`+Visibility`). Test seams: a
    /// test cannot show or miniaturise a window.
    var isWindowVisible: @MainActor (NSWindow) -> Bool = { $0.occlusionState.contains(.visible) }
    var isWindowMiniaturized: @MainActor (NSWindow) -> Bool = { $0.isMiniaturized }
    /// Whether the window server may still read a layer surface (`+Layer`). A test seam: tests pick the rotation.
    var isLayerStoreInUse: @MainActor (TerminalBackingStore) -> Bool = { $0.isInUse }

    /// Marked text, insertion point, the key being interpreted and the reported focus state.
    var input = TerminalInputState()
    /// Where `paste(_:)` reads text and `copy(_:)` writes it.
    let pasteboard: NSPasteboard
    /// T11: viewport, its rows while scrolled up, selection, mouse, paste (`+Viewport`, `+Selection`, `+Mouse`,
    /// `+Paste`). `scrollsToBottomOnInput` comes from `KiteTerminalOptions` (`terminal.scrollToBottomOnInput`).
    var viewport = TerminalViewport()
    var viewportRows: [TerminalRenderRow] = []
    var selection: TerminalSelection?
    var mouse = TerminalMouseState()
    var scrollsToBottomOnInput = true
    let pasteConfirmer: any TerminalPasteConfirming
    /// T12: ⌘-hover, ⌘-click, find (`+LinkHover`, `+LinkClick`, `+Find`). `KiteTerminalSession` sets `linkHandler`
    /// and `projectRoot` (its `file://` links open in the editor, Q5; T12w); `localHostNames` keeps its default.
    var linkHover = TerminalLinkHoverState()
    var linkHandler: any TerminalLinkHandling
    var projectRoot: String?
    var localHostNames = KiteLocalHostNames.current()
    var find: TerminalFindController?
    /// The find bar's card colours (`TerminalTheme.findBar`): given to the bar when it is made and on every change.
    var findBarColors: TerminalFindBarColors? {
        didSet { find?.bar.colors = findBarColors }
    }

    /// T15: the accessibility text, notification limiters, output announcer and their seams (`+Accessibility…`).
    var accessibility = TerminalAccessibilityState()

    /// The rows as last taken from the engine, one per screen row.
    private(set) var rows: [TerminalRenderRow] = []
    private(set) var cursor = TerminalCursorPosition(row: 0, column: 0)
    /// The DECSCUSR style as of the last frame; the engine's emulator starts with the default until the first frame.
    private(set) var cursorStyle = TerminalDefaults.cursorStyle
    /// The rects invalidated by the last frame, theme or font change (read by tests).
    private(set) var lastInvalidatedRects: [CGRect] = []
    /// The view's own copy of its pixels and what it still has to draw: for `draw(_:)` (round B2, `+Backing`) and
    /// for the layer's surfaces (round B5, `+Layer`); every invalidation marks both.
    var backing = TerminalBackingState()
    var layerBacking = TerminalBackingState()
    var blink = TerminalCursorBlink()
    var blinkTimer: Timer?
    let cursorOverlay = TerminalCursorOverlayView(frame: .zero) // shows the blinking cursor (B4, `+CursorOverlay`)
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
    ///   - linkHandler: opens ⌘-clicked links; nil: a `WorkspaceTerminalLinkHandler` (never launches a file).
    convenience init(
        engine: TerminalEngine,
        fontName: String,
        fontSize: Double,
        theme: TerminalTheme,
        logger: Logger,
        reduceMotion: @escaping @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
        workspaceNotifications: NotificationCenter = NSWorkspace.shared.notificationCenter,
        pasteboard: NSPasteboard = .general,
        pasteConfirmer: any TerminalPasteConfirming = AlertPasteConfirmer(),
        linkHandler: (any TerminalLinkHandling)? = nil
    ) {
        self.init(
            engine: engine, fontName: fontName, fontSize: fontSize, colors: TerminalRenderColors(theme: theme),
            logger: logger, reduceMotion: reduceMotion, workspaceNotifications: workspaceNotifications,
            pasteboard: pasteboard, pasteConfirmer: pasteConfirmer, linkHandler: linkHandler
        )
    }

    /// - Parameter wakeScheduler: how the coalesced wake reaches the main actor (a seam for tests).
    init(
        engine: TerminalEngine,
        fontName: String,
        fontSize: Double,
        colors: TerminalRenderColors,
        logger: Logger,
        reduceMotion: @escaping @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
        workspaceNotifications: NotificationCenter = NSWorkspace.shared.notificationCenter,
        pasteboard: NSPasteboard = .general,
        pasteConfirmer: any TerminalPasteConfirming = AlertPasteConfirmer(),
        linkHandler: (any TerminalLinkHandling)? = nil,
        wakeScheduler: @escaping TerminalWakeCoalescer.Scheduler = TerminalWakeCoalescer.mainActorTask
    ) {
        self.engine = engine
        wakeCoalescer = TerminalWakeCoalescer(schedule: wakeScheduler)
        self.pasteboard = pasteboard
        self.pasteConfirmer = pasteConfirmer
        self.linkHandler = linkHandler ?? WorkspaceTerminalLinkHandler(logger: logger)
        self.fontName = fontName
        self.fontSize = fontSize
        self.reduceMotion = reduceMotion
        self.logger = logger
        let fonts = TerminalFontResolver.fontSet(name: fontName, size: fontSize, logger: logger)
        renderer = TerminalGridRenderer(
            fonts: fonts, scale: TerminalRenderLayout.defaultBackingScale, colors: colors
        )
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        blink.isStyleBlinking = cursorStyle.blinking
        blink.isReduceMotionOn = reduceMotion()
        startDisplayLink()
        installCursorOverlay()
        observeReduceMotion(workspaceNotifications)
        let coalescer = wakeCoalescer
        engine.setOnChange { [weak self] in
            coalescer.request { [weak self] in self?.outputDidArrive() }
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

    /// Copies `dirtyRect` from the backing store when it can serve the context (`+Backing`), else draws it directly.
    /// AppKit's display cycle does not come here: it calls `updateLayer()` (`+Layer`).
    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext, !drawFromBackingStore(dirtyRect, in: context) else {
            return
        }
        backing.lastPath = .direct(rows: renderer.rowRange(intersecting: dirtyRect, rowCount: drawnRows.count))
        renderer.draw(
            rows: drawnRows, in: context, clip: dirtyRect, cursor: contentCursor, markedText: drawnMarkedText,
            selection: selectionDrawState, overlay: overlayDrawState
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

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onEffectiveAppearanceChange?()
    }

    /// The display link is paused (nothing to draw). Read by tests.
    var isDisplayLinkPaused: Bool {
        displayLink?.isPaused ?? true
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
        renderer.apply(fonts: fonts, scale: backingScale(window))
        recomputeGrid()
        invalidate([bounds])
    }

    /// Columns × rows that fit the bounds; reports and applies a change. An empty frame (not laid out yet) has no
    /// grid: nothing is reported and the engine keeps its size, so a zero frame never reaches the PTY.
    private func recomputeGrid() {
        guard !bounds.isEmpty else {
            return
        }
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

    /// Marks `rects` for redraw, in the backing store and on screen, and remembers them for tests.
    func invalidate(_ rects: [CGRect]) {
        markBacking(rects)
        invalidateDisplay(rects)
    }

    /// Marks `rects` for copying to the screen only (the backing store already knows what to draw), remembers them
    /// for tests and brings the blinking cursor's overlay up to date.
    func invalidateDisplay(_ rects: [CGRect]) {
        lastInvalidatedRects = rects
        accessibility.text = nil // what is drawn changed: rebuilt when an assistive app next asks
        for rect in rects {
            setNeedsDisplay(rect)
        }
        updateCursorOverlay(invalidated: rects)
    }

    private func startDisplayLink() {
        linkTarget.view = self
        let link = displayLink(target: linkTarget, selector: #selector(TerminalDisplayLinkTarget.tick(_:)))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    /// The engine has output (one coalesced wake): wake the display link, then let the owner read host changes.
    func outputDidArrive() {
        displayLink?.isPaused = false
        onWake?()
    }

    func pauseDisplayLink() {
        displayLink?.isPaused = true
    }

    /// Stores the frame's rows and cursor; returns the rows whose drawing changed (before neighbours are added).
    func store(_ frame: TerminalFrame) -> IndexSet {
        var changed = IndexSet()
        if frame.renderRows.count == frame.rows, frame.redrawsEverything || rows.count != frame.rows {
            rows = frame.renderRows
            changed.insert(integersIn: 0 ..< frame.rows)
        } else {
            rows = Self.rows(rows, shiftedUpBy: frame.shiftedLines)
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
