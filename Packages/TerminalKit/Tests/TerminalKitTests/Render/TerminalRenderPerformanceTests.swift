import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Opt-in frame times of the own renderer (ADR 0031 D10; `make perf-terminal-render`, `KITE_PERF_TESTS=1`): a
/// 200 × 60 grid at 2× into an offscreen bitmap, mixed styled content from a seed, through the same view and renderer
/// code the app runs. (1) full redraw: invalidate everything, draw; (2) scrolling: feed one new line at the bottom,
/// take the frame, then the view's own `draw(_:)` for what it invalidated, as AppKit calls it (round B2; the earlier
/// method, the renderer drawing the invalidated rects straight from the rows, is kept as `scroll-old-method`).
/// 3 runs × 120 frames each; no target yet, so the numbers are printed (`KITE-RENDER-PERF` lines) and only checked
/// to be finite and positive.
@MainActor
struct TerminalRenderPerformanceTests {
    nonisolated static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    static let columns = 200
    static let rows = 60
    static let scale: CGFloat = 2
    static let runs = 3
    static let framesPerRun = 120
    static let seed: UInt64 = 0x7E87E8

    /// A 200 × 60 view at 2× with the screen full of generated lines, and the generator for more.
    private static func makeView() throws -> (TerminalGridView, TerminalEngine, RenderPerfContent) {
        let engine = TerminalEngine(columns: columns, rows: rows)
        let view = try TerminalGridView(
            engine: engine,
            fontName: TerminalTestSupport.missingFontName,
            fontSize: RenderTestSupport.fontSize,
            theme: KiteSkyTheme.theme(.dark),
            logger: TerminalTestSupport.logger,
            reduceMotion: { true },
            workspaceNotifications: NotificationCenter()
        )
        view.renderer.apply(fonts: RenderTestSupport.fonts(), scale: scale)
        let metrics = view.renderer.metrics
        view.setFrameSize(CGSize(
            width: CGFloat(columns) * metrics.cellWidth, height: CGFloat(rows) * metrics.cellHeight
        ))
        var content = RenderPerfContent(seed: seed, columns: columns)
        let screen = (0 ..< rows).map { _ in content.nextLine() }.joined(separator: "\r\n")
        engine.feed(Array(screen.utf8))
        view.renderNextFrame()
        return (view, engine, content)
    }

    private static func drawInvalidated(_ view: TerminalGridView, into canvas: OffscreenCanvas) {
        for rect in view.lastInvalidatedRects {
            view.renderer.draw(rows: view.rows, in: canvas.context, clip: rect, cursor: view.cursorDrawState)
        }
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func fullScreenRedraw() throws {
        let (view, _, _) = try Self.makeView()
        let canvas = try OffscreenCanvas(size: view.bounds.size, scale: Self.scale)
        try Self.measure("full-redraw") {
            view.invalidate([view.bounds])
            Self.drawInvalidated(view, into: canvas)
        }
    }

    /// M5: one line fed at the bottom, the frame the engine reports for it, then exactly the drawing the view does
    /// for it: its `draw(_:)` for the rects it invalidated, into the bitmap as the current graphics context.
    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func scrollingOneLinePerFrame() throws {
        var (view, engine, content) = try Self.makeView()
        let canvas = try OffscreenCanvas(size: view.bounds.size, scale: Self.scale)
        Self.present(view, rect: view.bounds, into: canvas)
        try Self.measure("scroll") {
            engine.feed(Array(("\r\n" + content.nextLine()).utf8))
            view.renderNextFrame()
            Self.present(view, rect: view.lastInvalidatedRects.reduce(CGRect.null) { $0.union($1) }, into: canvas)
        }
    }

    /// M5 as measured in rounds A and B1, kept so the change of method is visible: the renderer draws each
    /// invalidated rect straight from the view's rows.
    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func scrollingOneLinePerFrameOldMethod() throws {
        var (view, engine, content) = try Self.makeView()
        let canvas = try OffscreenCanvas(size: view.bounds.size, scale: Self.scale)
        Self.drawInvalidated(view, into: canvas)
        try Self.measure("scroll-old-method") {
            engine.feed(Array(("\r\n" + content.nextLine()).utf8))
            view.renderNextFrame()
            Self.drawInvalidated(view, into: canvas)
        }
    }

    /// The view's `draw(_:)` for `rect` into `canvas`, with the canvas as the current graphics context.
    private static func present(_ view: TerminalGridView, rect: CGRect, into canvas: OffscreenCanvas) {
        guard !rect.isNull, !rect.isEmpty else {
            return
        }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas.context, flipped: true)
        canvas.context.saveGState()
        canvas.context.clip(to: rect)
        view.draw(rect)
        canvas.context.restoreGState()
    }

    /// Runs `frame` `framesPerRun` times per run; prints each run's median and max and the summary over runs.
    private static func measure(_ name: String, frame: () -> Void) throws {
        let clock = ContinuousClock()
        var medians: [Double] = []
        for run in 1 ... runs {
            var times: [Double] = []
            for _ in 0 ..< framesPerRun {
                let elapsed = clock.measure(frame)
                times.append(milliseconds(elapsed))
            }
            let sorted = times.sorted()
            let median = sorted[sorted.count / 2]
            let maximum = try #require(sorted.last)
            print("KITE-RENDER-PERF \(name) run=\(run) median=\(format(median)) max=\(format(maximum))")
            #expect(median.isFinite && median > 0 && maximum.isFinite)
            medians.append(median)
        }
        let sorted = medians.sorted()
        print(
            "KITE-RENDER-PERF \(name) summary medians min=\(format(sorted[0])) "
                + "median=\(format(sorted[sorted.count / 2])) max=\(format(sorted[sorted.count - 1])) "
                + "(\(columns)x\(rows) @\(Int(scale))x, \(framesPerRun) frames x \(runs) runs)"
        )
    }

    private static func milliseconds(_ duration: Duration) -> Double {
        let (seconds, attoseconds) = duration.components
        return Double(seconds) * 1000 + Double(attoseconds) / 1e15
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.3f", value)
    }
}
