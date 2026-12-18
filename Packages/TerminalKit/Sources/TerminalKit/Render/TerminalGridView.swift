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
    /// Which Option key acts as Meta (DECISIONS 2026-11-04 Q3: left by default; T10/Settings set it). `keyOptions`,
    /// when set, wins.
    var optionAsMeta: OptionAsMeta = .left
    /// The Settings choices shared by every open tab (AUDIT3 ST11), read at each key; the session provider sets it.
    var keyOptions: TerminalKeyOptions?
    /// Shift-Return as a new line and copy on select (`+KeyInput`, `+Mouse`), read when they apply so Settings changes
    /// reach open tabs; the session provider sets it.
    var inputBehavior: @MainActor () -> TerminalInputBehavior = { TerminalInputBehavior() }
    /// The agent CLI in the pty's foreground now, read at a Shift-Return (CODEXNL); the session sets it.
    var foregroundAgent: @MainActor () -> AgentToolKind? = { nil }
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
    /// Scrolls waiting for the next display frame (`+ViewportScroll`, KX-07).
    var viewportScroll = TerminalViewportScrollState()
    /// The "new output below" state and pill (`+NewOutput`, KX-05).
    var newOutput = TerminalNewOutputIndicator()
    let newOutputPill = TerminalNewOutputPill(frame: .zero)
    var selection: TerminalSelection? {
        didSet {
            if selection != oldValue {
                takeSelectionSnapshot()
            }
        }
    }

    /// The selected text of the selection's on-screen lines, for keeping it while output redraws (brief KE-A).
    var selectionSnapshot: TerminalSelectionSnapshot?
    /// A stale snapshot, an owed full check and a pending clear (`+SelectionKeeping`, KE-A fix round 1).
    var selectionKeeping = TerminalSelectionKeepingState()
    var mouse = TerminalMouseState()
    var scrollsToBottomOnInput = true
    let pasteConfirmer: any TerminalPasteConfirming
    /// Drops and ⌘V of files and images (step 50 W2, A8; `+Drop`, `+Paste`).
    let transfer = TerminalTransferController()
    /// T12: ⌘-hover, ⌘-click, find (`+LinkHover`, `+LinkClick`, `+Find`). `KiteTerminalSession` sets `linkHandler`
    /// and `projectRoot` (its `file://` links open in the editor, Q5; T12w); `localHostNames` keeps its default.
    var linkHover = TerminalLinkHoverState()
    var linkHandler: any TerminalLinkHandling
    var projectRoot: String?
    var localHostNames = KiteLocalHostNames.current()
    /// Brief 49 P3: the shell's folder as the process has it, for a `path:line[:col]` when OSC 7 reported none (set by
    /// `KiteTerminalSession`); the resolve-and-open task of the last such click (tests wait on it).
    var shellFolder: (@MainActor () async -> URL?)?
    var pathLinkTask: Task<Void, Never>?
    /// Step 50 X4b: an agent tool path or bare path is underlined once it is known to open (`+LinkHover`).
    let pathLinkVerifier = TerminalPathLinkVerifier()
    /// G11: an image path is underlined once its file is found (`+LinkHover`).
    let imagePathVerifier = TerminalImagePathVerifier()
    let folderPathVerifier = TerminalImagePathVerifier(resolve: TerminalFolderPathResolver.resolution)
    var find: TerminalFindController?
    /// The find bar's card colours (`TerminalTheme.findBar`): given to the bar when it is made and on every change.
    var findBarColors: TerminalFindBarColors? {
        didSet { find?.bar.colors = findBarColors }
    }

    /// T15: the accessibility text, notification limiters, output announcer and their seams (`+Accessibility…`).
    var accessibility = TerminalAccessibilityState()
    /// Brief 49 P4: the failed-command marks in the left padding (`+CommandBlocks`); read only while the session's
    /// shell integration is on (`tracksPromptMarks`, set by `KiteTerminalSession`).
    let failureMarkView = TerminalFailureMarkView(frame: .zero)
    var tracksPromptMarks = false
    /// G7: each encoded Return / Enter key, with its bytes, just before they are sent
    /// (`KiteTerminalSession+AgentTurns`).
    var onSubmitKey: ((_ bytes: [UInt8]) -> Void)?
    /// G7: the agent-turn row cue (`+AgentTurns`) and the last jump, which the next jump steps from.
    let turnCueView = TerminalTurnCueView(frame: .zero)
    var agentTurnJump: TerminalAgentTurnJump?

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
        finishSetup(workspaceNotifications: workspaceNotifications)
    }

    private func finishSetup(workspaceNotifications: NotificationCenter) {
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        // The background fill follows the dirty rect, which AppKit may extend past the bounds of a view that does
        // not clip (the macOS 14 default): it would paint over the failed-command marks beside the view.
        clipsToBounds = true
        blink.isStyleBlinking = cursorStyle.blinking
        blink.isReduceMotionOn = reduceMotion()
        startDisplayLink()
        installCursorOverlay()
        installTransfer()
        installNewOutputPill()
        installTurnCue()
        pathLinkVerifier.onResult = { [weak self] in self?.refreshLinkHover() }
        imagePathVerifier.onResult = { [weak self] in self?.refreshLinkHover() }
        folderPathVerifier.onResult = { [weak self] in self?.refreshLinkHover() }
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

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        recomputeGrid()
        transfer.layout()
        placeNewOutputPill()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        applyFonts()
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
