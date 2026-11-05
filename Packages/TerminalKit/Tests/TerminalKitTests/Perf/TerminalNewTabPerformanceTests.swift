import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// M10, TE-PERF-06 (brief T17): time on main for opening a tab's terminal: the provider's `makeSession` (engine,
/// view, fonts) and `start()` (validation, then the spawn is handed to a background task). The spawn itself runs off
/// main and is not in the number. 3 runs; run 1 also pays the first font resolution and view setup of the process.
///
/// Round B4: in round A–B3 run 1 also paid the test process's first `NSApplication.shared` (≈ 24 ms; the first
/// `NSView` creates it), which the app has done at launch, long before a tab opens. The test now creates it first
/// and times it alone (`app-init-ms`); `raw-ms` (run 1: `main-ms` + `app-init-ms`) is the number the old method gave.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct TerminalNewTabPerformanceTests {
    @Test func makeSessionAndStart() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let appInit = TermPerfReport.milliseconds(ContinuousClock().measure { _ = NSApplication.shared })
        let provider = KiteTerminalSessionProvider(loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"))
        var times: [Double] = []
        var rawTimes: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            let clock = ContinuousClock()
            var session: (any TerminalSession)?
            let elapsed = try clock.measure {
                let made = provider.makeSession(configuration: configuration)
                try made.start()
                session = made
            }
            let started = try #require(session)
            defer { started.terminate() }
            let milliseconds = TermPerfReport.milliseconds(elapsed)
            let raw = milliseconds + (run == 1 ? appInit : 0)
            TermPerfReport.run("new-tab", run: run, [
                ("main-ms", milliseconds), ("app-init-ms", run == 1 ? appInit : 0), ("raw-ms", raw),
            ])
            times.append(milliseconds)
            rawTimes.append(raw)
            try await waitUntilRunning(started)
        }
        TermPerfReport.summary("new-tab", unit: "ms", values: times, note: "makeSession + start on main")
        TermPerfReport.summary(
            "new-tab-raw", unit: "ms", values: rawTimes, note: "run 1 with the process's first NSApplication.shared"
        )
    }

    /// Waits until the spawn returned, so the next run does not overlap this one's spawn.
    private func waitUntilRunning(_ session: any TerminalSession) async throws {
        let kite = try #require(session as? KiteTerminalSession)
        let running = try await TerminalTestSupport.waitUntil { kite.state == .running }
        #expect(running)
    }
}
