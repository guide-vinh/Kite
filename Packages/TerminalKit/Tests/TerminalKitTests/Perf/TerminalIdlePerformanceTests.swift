import AppKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// M8, TE-PERF-05 (brief T17): a real session at the shell prompt with a blinking cursor, 30 s; this process's CPU
/// time delta (`getrusage`, every thread) and the shell's (`proc_pid_rusage`) over the wall time, in %.
///
/// The window cannot become key in the test runner without activating the app, so the view's `isWindowKey` seam
/// says it is and `updateWindowKeyState()` starts the blink timer the way a key window does. Reduce Motion, when the
/// host has it on, is switched off in the view's blink state so the cursor blinks. `blink-draw-ms` is the median
/// `draw(_:)` of the cursor row into an offscreen 2x bitmap (round A's estimate of the blink redraw).
///
/// Round B4 found that the blink redraws do run in the window that is not on screen: the main run loop's Core
/// Animation commit displays the view's layer (AppKit records `draw(_:)` into a display list and replays it into the
/// layer's backing store). `blink-cycle-ms` is that whole cost per blink in main-thread CPU time
/// (`TermPerfBlinkCycle`), `blink-cycle-pct` the CPU it adds at the blink rate.
///
/// Round B4: each run first measures a baseline window of the same length in the same process with no session
/// (the test runner's own idle cost), then the session window. `process-pct` is the raw number as before;
/// `net-pct` = session − baseline is the terminal's own cost. Both windows also report wake-ups per second and the
/// CPU per thread name (`idle-thread` lines).
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct TerminalIdlePerformanceTests {
    static let columns = 80
    static let rows = 24
    static let idleDuration: Duration = .seconds(30)
    static let settleDuration: Duration = .seconds(1)
    static let drawSamples = 100
    /// Thread groups using less CPU than this over a window are not listed.
    static let threadLineMinimumMilliseconds = 1.0
    private static let percent = 100.0
    private static let millisecondsPerSecond = 1000.0

    @Test func idleWithBlinkingCursor() async throws {
        var series: [String: [Double]] = [:]
        for run in 1 ... TermPerfReport.runs {
            let baseline = try await Self.baselineOnce()
            let result = try await Self.idleOnce()
            let net = result.window.percent - baseline.percent
            TermPerfReport.run("idle", run: run, [
                ("process-pct", result.window.percent), ("shell-pct", result.shell),
                ("blink-draw-ms", result.drawMilliseconds), ("blink-draw-pct", result.drawPercent),
                ("reduce-motion-overridden", result.overridden ? 1 : 0),
                ("baseline-pct", baseline.percent), ("net-pct", net),
                ("wakeups-per-s", result.window.wakeupsPerSecond),
                ("baseline-wakeups-per-s", baseline.wakeupsPerSecond),
                ("blink-cycle-ms", result.cycleMilliseconds), ("blink-cycle-pct", result.cyclePercent),
            ])
            Self.reportThreads(run: run, window: "baseline", baseline)
            Self.reportThreads(run: run, window: "session", result.window)
            series["idle-process", default: []].append(result.window.percent)
            series["idle-shell", default: []].append(result.shell)
            series["idle-baseline", default: []].append(baseline.percent)
            series["idle-net", default: []].append(net)
            series["idle-blink-cycle", default: []].append(result.cyclePercent)
        }
        let note = "\(TermPerfReport.seconds(Self.idleDuration)) s at a sh prompt, blink timer running"
        for metric in ["idle-process", "idle-shell", "idle-baseline", "idle-net", "idle-blink-cycle"] {
            TermPerfReport.summary(metric, unit: "%", values: series[metric] ?? [], note: note)
        }
    }

    private struct IdleResult {
        var window: TermPerfIdleWindow
        var shell: Double
        var drawMilliseconds: Double
        var drawPercent: Double
        var cycleMilliseconds: Double
        var cyclePercent: Double
        var overridden: Bool
    }

    private static func reportThreads(run: Int, window: String, _ measured: TermPerfIdleWindow) {
        TermPerfReport.threads(
            "idle-thread", run: run, window: window, measured.threads, wall: measured.wall,
            minimumMilliseconds: threadLineMinimumMilliseconds
        )
    }

    /// The same window with no session: the test process's own idle cost.
    private static func baselineOnce() async throws -> TermPerfIdleWindow {
        _ = NSApplication.shared
        try await Task.sleep(for: settleDuration)
        return try await TermPerfIdleWindow.measure(for: idleDuration)
    }

    private static func idleOnce() async throws -> IdleResult {
        let host = try TermPerfSessionHost(columns: columns, rows: rows)
        defer { host.close() }
        try await host.start()
        let pid = try KiteSessionTestSupport.pid(of: host.session)
        let overridden = host.view.blink.isReduceMotionOn
        host.view.blink.isReduceMotionOn = false
        host.view.isWindowKey = { _ in true }
        host.view.updateWindowKeyState()
        try await Task.sleep(for: settleDuration)
        while host.presentFrame() {}
        try #require(host.view.blinkTimer != nil, "the blink timer runs")
        let shell = try #require(TermPerfCPUTime.processSeconds(pid: pid))
        let window = try await TermPerfIdleWindow.measure(for: idleDuration)
        let shellAfter = try #require(TermPerfCPUTime.processSeconds(pid: pid))
        let draw = cursorRowDrawMilliseconds(host)
        let cycle = try TermPerfBlinkCycle.milliseconds(host.view)
        stopBlinking(host.view)
        let blinkSeconds = TermPerfReport.seconds(TerminalKitTiming.cursorBlinkInterval)
        return IdleResult(
            window: window,
            shell: (shellAfter - shell) / window.wall * percent,
            drawMilliseconds: draw,
            drawPercent: draw / millisecondsPerSecond / blinkSeconds * percent,
            cycleMilliseconds: cycle,
            cyclePercent: cycle / millisecondsPerSecond / blinkSeconds * percent,
            overridden: overridden
        )
    }

    /// Takes back the key-window seam so the blink timer stops: a view left with it keeps a repeating timer on the
    /// main run loop after the session closed, and the next runs (and the baseline) would pay its wake-ups.
    private static func stopBlinking(_ view: TerminalGridView) {
        view.isWindowKey = { _ in false }
        view.updateWindowKeyState()
    }

    /// Median time of the view's `draw(_:)` for the cursor row, as one blink redraws it.
    private static func cursorRowDrawMilliseconds(_ host: TermPerfSessionHost) -> Double {
        let height = host.view.renderer.metrics.cellHeight
        let rect = CGRect(
            x: 0, y: CGFloat(host.view.cursor.row) * height, width: host.view.bounds.width, height: height
        )
        let clock = ContinuousClock()
        let samples = (0 ..< drawSamples).map { _ in
            TermPerfReport.milliseconds(clock.measure { host.draw(rect) })
        }
        return TermPerfReport.median(samples)
    }
}
