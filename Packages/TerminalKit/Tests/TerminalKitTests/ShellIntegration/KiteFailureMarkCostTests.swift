import AppKit
import CoreKit
import Foundation
@testable import TerminalCore
@testable import TerminalKit
import Testing

/// Brief 49 fix round 2, S1: the Kite view's failure-mark update after a frame or a scroll reads only the prompts of
/// the rows in view from the screen's mark index. At 100,000 scrollback lines full of prompts one update stays within
/// ADR 0031 D10's main-thread stall budget wherever the view is, and output without marks never walks the scrollback.
@MainActor
struct KiteFailureMarkCostTests {
    /// ADR 0031 D10: the main thread never stalls longer than this.
    static let stallBudget = Duration.milliseconds(50)
    private static let columns = 80
    private static let rows = 50
    private nonisolated static let commandsPerFeed = 1000

    private static func rebuildCount(_ session: KiteTerminalSession) -> Int {
        session.engine.withState { $0.emulator.screen.scrollbackMarks.rebuildCount }
    }

    /// Commands `range` with two output lines each, odd ones exit 1, signed with `nonce`.
    private nonisolated static func commands(_ range: Range<Int>, nonce: String) -> [UInt8] {
        var stream = ""
        for index in range {
            stream += ShellIntegrationStream.promptStart + ShellIntegrationStream.command(
                "cmd\(index)", nonce: nonce, output: ["a", "b"], exit: index % 2
            )
        }
        return ShellIntegrationStream.bytes(stream + ShellIntegrationStream.promptStart + "% ")
    }

    private static func session(in directory: URL) throws -> (KiteTerminalSession, String, NSView) {
        let options = KiteTerminalOptions(scrollbackLines: TerminalDefaults.maxScrollbackLines)
        let session = try KiteSessionTestSupport.makeSession(
            ShellIntegrationStream.configuration(in: directory), options: options
        )
        let host = NSView()
        host.addSubview(session.gridView)
        session.engine.resize(columns: columns, rows: rows)
        return try (session, #require(session.environment["KITE_SHELL_INTEGRATION_NONCE"]), host)
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aMarkUpdateAtAFullScrollbackStaysWithinTheStallBudget() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, nonce, host) = try Self.session(in: directory)
        // Filled off the main actor (the engine is fed from any thread), so other main-actor tests running in
        // parallel are not held up for the seconds a debug build takes.
        let engine = session.engine
        await Task.detached {
            var next = 0
            while engine.scrollbackCount < TerminalDefaults.maxScrollbackLines {
                engine.feed(Self.commands(next ..< next + Self.commandsPerFeed, nonce: nonce))
                next += Self.commandsPerFeed
            }
        }.value
        session.applyHostChanges()
        let view = session.gridView
        view.renderNextFrame()
        let clock = ContinuousClock()
        var slowest = Duration.zero
        for scroll in [0, TerminalDefaults.maxScrollbackLines, -TerminalDefaults.maxScrollbackLines / 2] {
            view.scrollViewport(by: scroll)
            for _ in 0 ..< 3 {
                slowest = max(slowest, clock.measure { view.updateFailureMarks() })
            }
            #expect(!view.failureMarkView.marks.isEmpty, "every other prompt failed")
        }
        #expect(Self.rebuildCount(session) == 0)
        #expect(slowest <= Self.stallBudget, "slowest update \(slowest)")
        #expect(host.subviews.contains(view.failureMarkView))
    }

    @Test func outputWithoutMarksDoesNotRebuildTheRecords() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, nonce, _) = try Self.session(in: directory)
        session.engine.feed(Self.commands(0 ..< 200, nonce: nonce))
        session.gridView.renderNextFrame()
        let before = session.shellPromptRecords()
        for _ in 0 ..< 20 {
            session.engine.feed(ShellIntegrationStream.bytes(String(repeating: "plain output\r\n", count: 500)))
            session.gridView.renderNextFrame()
        }
        #expect(Self.rebuildCount(session) == 0)
        #expect(session.shellPromptRecords().map(\.promptLine) == before.map(\.promptLine))
        session.engine.resize(columns: Self.columns / 2, rows: Self.rows) // a reflow renumbers: one rebuild
        #expect(Self.rebuildCount(session) == 1)
    }
}
