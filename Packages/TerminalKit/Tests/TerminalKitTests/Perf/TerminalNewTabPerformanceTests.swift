import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// M10, TE-PERF-06 (brief T17): time on main for opening a tab's terminal: the provider's `makeSession` (engine,
/// view, fonts) and `start()` (validation, then the spawn is handed to a background task). The spawn itself runs off
/// main and is not in the number. 3 runs; run 1 also pays the first font resolution and view setup of the process.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct TerminalNewTabPerformanceTests {
    @Test func makeSessionAndStart() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let provider = KiteTerminalSessionProvider(loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"))
        var times: [Double] = []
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
            TermPerfReport.run("new-tab", run: run, [("main-ms", milliseconds)])
            times.append(milliseconds)
            try await waitUntilRunning(started)
        }
        TermPerfReport.summary("new-tab", unit: "ms", values: times, note: "makeSession + start on main")
    }

    /// Waits until the spawn returned, so the next run does not overlap this one's spawn.
    private func waitUntilRunning(_ session: any TerminalSession) async throws {
        let kite = try #require(session as? KiteTerminalSession)
        let running = try await TerminalTestSupport.waitUntil { kite.state == .running }
        #expect(running)
    }
}
