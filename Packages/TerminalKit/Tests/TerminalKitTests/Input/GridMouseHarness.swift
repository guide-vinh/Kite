import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Drives the REAL own-terminal view (`TerminalGridView`, Kite Sky theme) with mouse, wheel, copy and paste (brief
/// T11 B), like `GridInputHarness`: the view is the content view and first responder of a window that is never shown,
/// events are built with `NSEvent.mouseEvent` and handed to the view's overrides, and nothing is posted to the system.
/// Each harness uses its own pasteboard (never the general one), a `FakePasteConfirmer` and a `SpyLinkHandler` (T12:
/// no test ever opens a link).
@MainActor
final class GridMouseHarness {
    static let frame = NSRect(x: 0, y: 0, width: 640, height: 240)
    static let columns = 80
    static let rows = 24

    let engine: TerminalEngine
    let view: TerminalGridView
    let window: NSWindow
    let pasteboard: NSPasteboard
    let confirmer: FakePasteConfirmer
    let links = SpyLinkHandler()
    private(set) var bytes: [UInt8] = []

    /// - Parameters:
    ///   - variant, frame: the Kite Sky variant and the window's content size (T12 renders use the dark variant and a
    ///     smaller window; the window's appearance follows the variant).
    init(
        scrollbackLines: Int = TerminalDefaults.scrollbackLines, confirmer: FakePasteConfirmer = .init(),
        variant: KiteSkyTheme.Variant = .light, frame: NSRect = GridMouseHarness.frame
    ) throws {
        _ = NSApplication.shared
        engine = TerminalEngine(columns: Self.columns, rows: Self.rows, scrollbackLines: scrollbackLines)
        pasteboard = NSPasteboard(name: NSPasteboard.Name("kite.test.\(UUID().uuidString)"))
        pasteboard.clearContents()
        self.confirmer = confirmer
        view = try TerminalGridView(
            engine: engine,
            fontName: TerminalTestSupport.missingFontName,
            fontSize: RenderTestSupport.fontSize,
            theme: KiteSkyTheme.theme(variant),
            logger: TerminalTestSupport.logger,
            reduceMotion: { false },
            workspaceNotifications: NotificationCenter(),
            pasteboard: pasteboard,
            pasteConfirmer: confirmer,
            linkHandler: links
        )
        ScrollerStylePin.pin(view)
        window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: variant == .dark ? .darkAqua : .aqua)
        window.isReleasedWhenClosed = false
        // Stands for a window on screen: `cacheDisplay` snapshots go through `updateLayer()` (brief T17-mem).
        view.isWindowVisible = { _ in true }
        window.contentView = view
        window.makeFirstResponder(view)
        view.onInput = { [weak self] sent in
            self?.bytes += sent
        }
        view.renderNextFrame()
    }

    deinit {
        MainActor.assumeIsolated {
            view.stopAutoScroll()
            window.orderOut(nil)
            pasteboard.releaseGlobally()
        }
    }

    /// The grid as the view computed it from the window size.
    var gridColumns: Int {
        engine.gridSize.columns
    }

    var gridRows: Int {
        engine.gridSize.rows
    }

    /// Feeds program output and takes the frame, so the view's rows, viewport and selection are current.
    func feed(_ text: String) {
        engine.feed(Array(text.utf8))
        view.renderNextFrame()
    }

    /// Feeds `count` lines `prefix0`, `prefix1`, … each ending in CR LF.
    func feedLines(_ count: Int, prefix: String = "line") {
        feed((0 ..< count).map { "\(prefix)\($0)\r\n" }.joined())
    }

    func clearBytes() {
        bytes.removeAll()
    }

    /// A point in view coordinates: `column` and `row` count cells (fractions allowed; 2.5 is the middle of cell 2,
    /// 3.0 its right edge).
    func point(column: Double, row: Double) -> CGPoint {
        let metrics = view.renderer.metrics
        return CGPoint(x: column * metrics.cellWidth, y: row * metrics.cellHeight)
    }

    func mouseEvent(
        _ type: NSEvent.EventType, column: Double, row: Double, clickCount: Int = 1,
        modifiers: NSEvent.ModifierFlags = []
    ) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type,
            location: view.convert(point(column: column, row: row), to: nil),
            modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: clickCount,
            pressure: 1
        ))
    }

    /// Press at `from`, drag through `through` (each a column/row pair), release at the last point.
    func drag(
        from start: (Double, Double), through points: [(Double, Double)], clickCount: Int = 1,
        modifiers: NSEvent.ModifierFlags = []
    ) throws {
        try view.mouseDown(with: mouseEvent(
            .leftMouseDown, column: start.0, row: start.1, clickCount: clickCount, modifiers: modifiers
        ))
        for point in points {
            try view.mouseDragged(with: mouseEvent(
                .leftMouseDragged, column: point.0, row: point.1, clickCount: clickCount, modifiers: modifiers
            ))
        }
        let end = points.last ?? start
        try view.mouseUp(with: mouseEvent(
            .leftMouseUp, column: end.0, row: end.1, clickCount: clickCount, modifiers: modifiers
        ))
    }

    /// A click (press + release at the same point).
    func click(column: Double, row: Double, clickCount: Int = 1, modifiers: NSEvent.ModifierFlags = []) throws {
        try drag(from: (column, row), through: [], clickCount: clickCount, modifiers: modifiers)
    }

    /// A trackpad scroll of `lines` lines (precise deltas, positive = up) at the grid's top-left cell.
    func scroll(lines: Double, modifiers: MouseModifiers = []) {
        let height = view.renderer.metrics.cellHeight
        view.scrollWheel(
            TerminalWheelInput(deltaY: lines * height, isPrecise: true, modifiers: modifiers),
            at: point(column: 0.5, row: 0.5)
        )
    }

    /// The selection's text (`copy(_:)` onto the private pasteboard).
    func copiedText() -> String? {
        pasteboard.clearContents()
        view.copy(nil)
        return pasteboard.string(forType: .string)
    }

    /// The text of a drawn row, trailing blanks trimmed.
    static func text(of renderRow: TerminalRenderRow) -> String {
        let row = renderRow.row
        var text = ""
        for cell in row.cells where cell.width != .wideTail {
            text += row.text(of: cell)
        }
        while text.last == " " {
            text.removeLast()
        }
        return text
    }

    /// The texts of the rows the view draws now.
    var drawnTexts: [String] {
        view.drawnRows.map(Self.text(of:))
    }
}
