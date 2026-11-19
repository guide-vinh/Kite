import AppKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// Brief KE-D item 2: idle CPU with a blinking cursor on both engines, in the harness of `TerminalIdlePerformanceTests`
/// (T17 M8): a real session at a `sh` prompt, 80 × 24, window never ordered on screen and not key, `idleDuration`
/// windows after `settleDuration`. Each run measures, in this order, a baseline window with no session, the Kite
/// session (`TermPerfSessionHost`), then the SwiftTerm session (`ParitySwiftTermSessionHost`).
/// - Kite: as M8, the view's `isWindowKey` seam says key so its blink timer runs; Reduce Motion off in its blink state.
/// - SwiftTerm: `caretViewTracksFocus = false` (SwiftTerm's own switch: the caret behaves as focused, so it blinks
///   though the window is not key), `reduceMotion` seam false, a blinking block (`setCursorStyle(.blinkBlock)`).
///   SwiftTerm blinks with a Core Animation opacity animation on its caret layer (render server), not with an app
///   timer; `caret-animating` says whether the animation was on the caret layer when the window started.
/// `process-pct` is this process's CPU (`getrusage`, all threads) over the window, `net-pct` the same minus the
/// run's baseline; `shell-pct` the shell's. Neither counts the render server. Opt-in, numbers only, no budget.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct EngineIdlePerformanceTests {
    static let columns = TerminalIdlePerformanceTests.columns
    static let rows = TerminalIdlePerformanceTests.rows
    static let idleDuration = TerminalIdlePerformanceTests.idleDuration
    static let settleDuration = TerminalIdlePerformanceTests.settleDuration
    private static let percent = 100.0

    private struct Idle {
        var window: TermPerfIdleWindow
        var shell: Double
        var extra: [(String, Double)]
    }

    @Test func idleWithBlinkingCursorBothEngines() async throws {
        var series: [String: [Double]] = [:]
        for run in 1 ... TermPerfReport.runs {
            let load = ParityLoadAverage.oneMinute()
            _ = NSApplication.shared
            try await Task.sleep(for: Self.settleDuration)
            let baseline = try await TermPerfIdleWindow.measure(for: Self.idleDuration)
            let kite = try await Self.kiteOnce()
            let swiftTerm = try await Self.swiftTermOnce()
            for (name, idle) in [("kite", kite), ("swiftterm", swiftTerm)] {
                let net = idle.window.percent - baseline.percent
                TermPerfReport.run("engine-idle-\(name)", run: run, [
                    ("process-pct", idle.window.percent), ("baseline-pct", baseline.percent), ("net-pct", net),
                    ("shell-pct", idle.shell), ("wakeups-per-s", idle.window.wakeupsPerSecond),
                    ("baseline-wakeups-per-s", baseline.wakeupsPerSecond),
                    ("load-before", load), ("load-after", ParityLoadAverage.oneMinute()),
                ] + idle.extra)
                Self.reportThreads(run: run, window: name, idle.window)
                series["engine-idle-\(name)-net", default: []].append(net)
                series["engine-idle-\(name)-process", default: []].append(idle.window.percent)
            }
            Self.reportThreads(run: run, window: "baseline", baseline)
            series["engine-idle-baseline", default: []].append(baseline.percent)
        }
        let note = "\(TermPerfReport.seconds(Self.idleDuration)) s at a sh prompt, blinking cursor, window not key"
        for (metric, values) in series.sorted(by: { $0.key < $1.key }) {
            TermPerfReport.summary(metric, unit: "%", values: values, note: note)
        }
    }

    private static func reportThreads(run: Int, window: String, _ measured: TermPerfIdleWindow) {
        TermPerfReport.threads(
            "engine-idle-thread", run: run, window: window, measured.threads, wall: measured.wall,
            minimumMilliseconds: TerminalIdlePerformanceTests.threadLineMinimumMilliseconds
        )
    }

    private static func kiteOnce() async throws -> Idle {
        let host = try TermPerfSessionHost(columns: columns, rows: rows)
        defer { host.close() }
        try await host.start()
        let pid = try KiteSessionTestSupport.pid(of: host.session)
        host.view.blink.isReduceMotionOn = false
        host.view.isWindowKey = { _ in true }
        host.view.updateWindowKeyState()
        try await Task.sleep(for: settleDuration)
        while host.presentFrame() {}
        try #require(host.view.blinkTimer != nil, "the blink timer runs")
        let (window, shell) = try await measure(pid: pid)
        host.view.isWindowKey = { _ in false }
        host.view.updateWindowKeyState()
        return Idle(window: window, shell: shell, extra: [("blink-timer", 1)])
    }

    private static func swiftTermOnce() async throws -> Idle {
        let host = try ParitySwiftTermSessionHost(columns: columns, rows: rows)
        defer { host.close() }
        try host.start()
        guard case let .running(pid) = host.session.state else {
            throw CancellationError()
        }
        host.view.reduceMotion = { false }
        host.view.caretViewTracksFocus = false
        host.terminal.setCursorStyle(.blinkBlock)
        try await Task.sleep(for: settleDuration)
        while host.presentFrame() {}
        let animating = host.view.subviews.contains { $0.layer?.animationKeys()?.isEmpty == false }
        let (window, shell) = try await measure(pid: pid)
        return Idle(window: window, shell: shell, extra: [("caret-animating", animating ? 1 : 0)])
    }

    private static func measure(pid: pid_t) async throws -> (TermPerfIdleWindow, Double) {
        let shellBefore = try #require(TermPerfCPUTime.processSeconds(pid: pid))
        let window = try await TermPerfIdleWindow.measure(for: idleDuration)
        let shellAfter = try #require(TermPerfCPUTime.processSeconds(pid: pid))
        return (window, (shellAfter - shellBefore) / window.wall * percent)
    }
}
