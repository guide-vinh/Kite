import AppKit
import QuartzCore
import TerminalCore
@testable import TerminalKit
import Testing

/// The Kite engine for the wheel harness (brief KX-07): a real `TerminalEngine` and `TerminalGridView` (120 × 40 or
/// `KX07_GRID`, 10 000 lines, Menlo 13, dark) as the content view of a window of scale 2 with its window-server
/// window, shown with `KX07_ON_SCREEN` (never key, never activated), drawn by AppKit's own display cycle
/// (`updateLayer()`), as `RealCycleHost`.
@MainActor
final class WheelKiteDriver: WheelEngineDriver {
    let engine: TerminalEngine
    let view: TerminalGridView
    private let window: FixedScaleWindow
    private(set) var sentBytes = 0
    private(set) var redrawnRows: [Int] = []

    let name = "kite"

    init() throws {
        _ = NSApplication.shared
        engine = TerminalEngine(
            columns: WheelHarness.columns, rows: WheelHarness.rows, scrollbackLines: ParityStream.scrollbackLines
        )
        view = try TerminalGridView(
            engine: engine,
            fontName: WheelHarness.fontName,
            fontSize: WheelHarness.fontSize,
            theme: KiteSkyTheme.theme(.dark),
            logger: TerminalTestSupport.logger,
            reduceMotion: { true },
            workspaceNotifications: NotificationCenter()
        )
        ScrollerStylePin.pin(view)
        window = FixedScaleWindow(scale: WheelHarness.scale, size: WheelHarness.windowSize, deferred: false)
        window.appearance = NSAppearance(named: .darkAqua)
        view.isWindowVisible = { _ in true }
        window.contentView = view
        view.viewDidChangeBackingProperties()
        let metrics = view.renderer.metrics
        window.setContentSize(NSSize(
            width: CGFloat(WheelHarness.columns) * metrics.cellWidth,
            height: CGFloat(WheelHarness.rows) * metrics.cellHeight
        ))
        if WheelHarness.isOnScreen {
            TestWindowScreen.orderFront(window, regardless: true) // shown, never made key or activated
        }
        window.makeFirstResponder(view)
        view.onInput = { [weak self] bytes in
            self?.sentBytes += bytes.count
        }
        view.renderNextFrame()
        let grid = engine.gridSize
        try #require(grid.columns == WheelHarness.columns && grid.rows == WheelHarness.rows)
    }

    func close() {
        window.orderOut(nil)
        window.contentView = nil
    }

    /// The chunk into the engine (the PTY reader thread does it in the app: not main), then the display link's tick.
    func feed(_ chunk: [UInt8]) -> Double {
        engine.feed(chunk)
        let start = ParityFrameTimes.threadMilliseconds()
        autoreleasepool {
            view.renderNextFrame()
        }
        return ParityFrameTimes.threadMilliseconds() - start
    }

    func wheel(_ event: NSEvent) {
        view.scrollWheel(with: event)
    }

    func display() {
        let shown = view.layer?.contents as AnyObject?
        autoreleasepool {
            window.displayIfNeeded()
            CATransaction.flush()
        }
        if let contents = view.layer?.contents as AnyObject?, contents !== shown {
            redrawnRows.append(view.lastRedrawnRows.count)
        }
    }

    /// Toward older lines: the scroll offset (compare two readings).
    var scrollPosition: Int {
        view.viewport.scrollOffset
    }
}
