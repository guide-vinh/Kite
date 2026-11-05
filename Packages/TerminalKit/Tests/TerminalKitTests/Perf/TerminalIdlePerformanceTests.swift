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
/// host has it on, is switched off in the view's blink state so the cursor blinks. AppKit does not draw a window
/// that is not on screen, so the blink's cursor-row redraws do not run: `blink-draw-ms` (median `draw(_:)` of the
/// cursor row at 2x) gives their cost, and `blink-draw-pct` the CPU they would add at the blink rate.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct TerminalIdlePerformanceTests {
    static let columns = 80
    static let rows = 24
    static let idleDuration: Duration = .seconds(30)
    static let settleDuration: Duration = .seconds(1)
    static let drawSamples = 100
    private static let percent = 100.0
    private static let millisecondsPerSecond = 1000.0

    @Test func idleWithBlinkingCursor() async throws {
        var processes: [Double] = []
        var shells: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            let result = try await Self.idleOnce()
            TermPerfReport.run("idle", run: run, [
                ("process-pct", result.process), ("shell-pct", result.shell),
                ("blink-draw-ms", result.drawMilliseconds), ("blink-draw-pct", result.drawPercent),
                ("reduce-motion-overridden", result.overridden ? 1 : 0),
            ])
            processes.append(result.process)
            shells.append(result.shell)
        }
        let note = "\(TermPerfReport.seconds(Self.idleDuration)) s at a sh prompt, blink timer running, no draws"
        TermPerfReport.summary("idle-process", unit: "%", values: processes, note: note)
        TermPerfReport.summary("idle-shell", unit: "%", values: shells, note: note)
    }

    private struct IdleResult {
        var process: Double
        var shell: Double
        var drawMilliseconds: Double
        var drawPercent: Double
        var overridden: Bool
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
        let clock = ContinuousClock()
        let start = clock.now
        let process = try #require(TermPerfCPUTime.processSeconds())
        let shell = try #require(TermPerfCPUTime.processSeconds(pid: pid))
        try await Task.sleep(for: idleDuration)
        let wall = TermPerfReport.seconds(clock.now - start)
        let processAfter = try #require(TermPerfCPUTime.processSeconds())
        let shellAfter = try #require(TermPerfCPUTime.processSeconds(pid: pid))
        let draw = cursorRowDrawMilliseconds(host)
        let blinkSeconds = TermPerfReport.seconds(TerminalKitTiming.cursorBlinkInterval)
        return IdleResult(
            process: (processAfter - process) / wall * percent,
            shell: (shellAfter - shell) / wall * percent,
            drawMilliseconds: draw,
            drawPercent: draw / millisecondsPerSecond / blinkSeconds * percent,
            overridden: overridden
        )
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
