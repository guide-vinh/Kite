import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Brief 49 fix round 2, N1, on both engines through the session: `C` and `D` marks a program prints (unsigned, or
/// signed with another nonce) while a command runs or at an idle prompt finish no command, paint no failure mark,
/// and leave the shell's own `D` to finish the command with its real status. The shell is never started.
@MainActor
struct ForgedShellMarkTests {
    @MainActor
    private final class Commands {
        var list: [ShellCommand] = []
    }

    private typealias Feed = @MainActor (String) -> Void

    private struct Engine {
        let feed: Feed
        let records: @MainActor () -> [TerminalPromptRecord]
        let failureMarks: @MainActor () -> [TerminalFailureMarkView.Mark]
        let nonce: String
    }

    private static func kite(in directory: URL, commands: Commands) throws -> Engine {
        let session = try KiteSessionTestSupport.makeSession(ShellIntegrationStream.configuration(in: directory))
        session.onShellCommand = { commands.list.append($0) }
        let host = NSView()
        host.addSubview(session.gridView)
        session.engine.resize(columns: 40, rows: 8)
        return try Engine(
            feed: { text in
                session.engine.feed(ShellIntegrationStream.bytes(text))
                session.applyHostChanges()
                session.gridView.renderNextFrame()
            },
            records: { session.shellPromptRecords() },
            failureMarks: { _ = host; return session.gridView.failureMarkView.marks },
            nonce: #require(session.environment["KITE_SHELL_INTEGRATION_NONCE"])
        )
    }

    private static func swiftTerm(in directory: URL, commands: Commands) throws -> Engine {
        let session = try TerminalTestSupport.makeSession(ShellIntegrationStream.configuration(in: directory))
        session.terminalView.setFrameSize(NSSize(width: 900, height: 420))
        session.onShellCommand = { commands.list.append($0) }
        let key = "KITE_SHELL_INTEGRATION_NONCE="
        let nonce = try #require(session.environment.first { $0.hasPrefix(key) }?.dropFirst(key.count))
        let view = try #require(session.kiteView)
        return Engine(
            feed: { text in
                view.feed(byteArray: ShellIntegrationStream.bytes(text)[...])
                session.handlePendingShellMarks()
                view.updateFailureMarks()
            },
            records: { session.shellPromptRecords() },
            failureMarks: { view.failureMarkView.marks },
            nonce: String(nonce)
        )
    }

    private static func check(_ engine: Engine, _ commands: Commands) {
        let stream = ShellIntegrationStream.self
        let wrongNonce = String(repeating: "0", count: engine.nonce.count)
        let forged = stream.forgedCommandMarks(exit: 1) + stream.osc("633;D;2;" + wrongNonce)
        engine.feed(stream.promptStart + "% cat log\r\n" + stream.osc("633;E;cat log;" + engine.nonce)
            + stream.commandStart(nonce: engine.nonce) + "line one\r\n" + forged + "line two\r\n")
        #expect(commands.list.isEmpty, "a forged D does not finish the running command")
        #expect(engine.records().first?.commandFinishedLine == nil)
        engine.feed(stream.commandFinished(0, nonce: engine.nonce) + stream.promptStart + "% ")
        #expect(commands.list.map(\.text) == ["cat log"])
        #expect(commands.list.first?.exitStatus == 0, "the shell's own D gives the status")
        engine.feed(forged + stream.promptStart + forged + "\r\n" + stream.promptStart + "% ")
        #expect(commands.list.count == 1)
        #expect(TerminalCommandBlocks.failedPrompts(in: engine.records()).isEmpty)
        #expect(engine.failureMarks().isEmpty, "no failure mark is painted")
    }

    @Test func kiteEngineIgnoresForgedCommandMarks() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let commands = Commands()
        try Self.check(Self.kite(in: directory, commands: commands), commands)
    }

    @Test func swiftTermEngineIgnoresForgedCommandMarks() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let commands = Commands()
        try Self.check(Self.swiftTerm(in: directory, commands: commands), commands)
    }

    /// The same stream with a real failure paints its mark on both engines (the check above is not vacuous).
    @Test(arguments: [true, false])
    func aRealFailureIsStillMarked(kiteEngine: Bool) throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let commands = Commands()
        let engine = try kiteEngine
            ? Self.kite(in: directory, commands: commands) : Self.swiftTerm(in: directory, commands: commands)
        let stream = ShellIntegrationStream.self
        engine.feed(stream.promptStart + stream.command("false", nonce: engine.nonce, output: [], exit: 1)
            + stream.promptStart + "% ")
        #expect(commands.list.first?.exitStatus == 1)
        #expect(TerminalCommandBlocks.failedPrompts(in: engine.records()).map(\.exitStatus) == [1])
        #expect(engine.failureMarks().map(\.exitStatus) == [1])
    }
}
