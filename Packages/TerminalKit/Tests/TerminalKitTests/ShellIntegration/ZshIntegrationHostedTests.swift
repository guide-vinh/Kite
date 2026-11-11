import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The zsh wrapper in a real zsh on a real PTY (brief 49 Peer 1, plan §7.3): the user's files each run once in order,
/// the commands come back with their text and status (nothing for a line starting with a space), and the integrated
/// shell leaks nothing: a child zsh, `setopt`, the prompt and history variables and the environment look as in zsh
/// without Kite in the same temp `HOME`, for an unset `ZDOTDIR`, one from the spawn environment and one the user's
/// `.zshenv` exports. The commands land in the user's own history file.
@MainActor
@Suite(.serialized, .timeLimit(ObservedChange.hangGuard))
struct ZshIntegrationHostedTests {
    /// Commands a session reported.
    @MainActor
    private final class Commands {
        var all: [ShellCommand] = []
    }

    private static let twoLineCommand = "echo 'one\ntwo'"

    private static func start(
        _ harness: ZshIntegrationHarness,
        setup: ShellIntegrationSetup?,
        commands: Commands
    ) async throws -> KiteTerminalSession {
        let session = try KiteSessionTestSupport.makeSession(harness.configuration(shellIntegration: setup))
        session.onShellCommand = { commands.all.append($0) }
        try await KiteSessionTestSupport.startAndWait(session)
        let prompted = try await KiteSessionTestSupport.waitForScreen(ZshIntegrationHarness.prompt, in: session)
        try #require(prompted, "no prompt: \(KiteSessionTestSupport.screenText(of: session))")
        return session
    }

    /// Types the probe line and waits for its files.
    private static func probe(_ session: KiteTerminalSession, _ harness: ZshIntegrationHarness, tag: String)
        async throws -> [String: String]
    {
        KiteSessionTestSupport.type(harness.probeLine(tag: tag), into: session)
        let done = try await TerminalTestSupport.waitUntil { harness.probesDone(tag: tag) }
        try #require(done, "probe \(tag) did not finish: \(KiteSessionTestSupport.screenText(of: session))")
        return try harness.probeResults(tag: tag)
    }

    private static func exit(_ session: KiteTerminalSession) async throws {
        KiteSessionTestSupport.type("exit", into: session)
        let ended = try await TerminalTestSupport.waitUntil { session.exitStatus != nil }
        try #require(ended)
    }

    @Test(arguments: [
        ZshIntegrationHarness.UserDotDirectory.unset, .spawnEnvironment, .exportedByZshenv,
    ])
    func theWrapperRunsTheUsersSetupReportsCommandsAndLeaksNothing(
        dotDirectory: ZshIntegrationHarness.UserDotDirectory
    ) async throws {
        let harness = try ZshIntegrationHarness(dotDirectory)
        defer { harness.remove() }
        let setup = try await ShellIntegrationInstaller().install(into: harness.wrapper)

        let plainCommands = Commands()
        let plain = try await Self.start(harness, setup: nil, commands: plainCommands)
        #expect(try harness.takeOrder() == ZshIntegrationHarness.startupFiles)
        let expected = try await Self.probe(plain, harness, tag: "plain")
        try await Self.exit(plain)
        #expect(plain.shellIntegrationStatus == .off)
        #expect(plainCommands.all.isEmpty)
        try? FileManager.default.removeItem(at: harness.historyFile) // the plain session's history; may be absent

        _ = try harness.takeOrder() // the plain probe's child `zsh -c` read the user's .zshenv once more
        let commands = Commands()
        let session = try await Self.start(harness, setup: setup, commands: commands)
        let order = try harness.takeOrder()
        #expect(order == ZshIntegrationHarness.startupFiles)
        // Nothing printed before the first prompt: it is on the first row, every other row is blank.
        let lines = KiteSessionTestSupport.screenLines(of: session.gridView)
        #expect(lines.first?.hasPrefix(ZshIntegrationHarness.prompt) == true)
        #expect(lines.dropFirst().allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty })
        for line in ["echo hi", "false", " echo secret", "echo 'one", "two'"] {
            KiteSessionTestSupport.type(line, into: session)
        }
        let reported = try await TerminalTestSupport.waitUntil { commands.all.count >= 3 }
        try #require(reported, "commands: \(commands.all.map(\.text))")
        #expect(commands.all.map(\.text) == ["echo hi", "false", Self.twoLineCommand])
        #expect(commands.all.map(\.exitStatus) == [0, 1, 0])
        #expect(session.shellIntegrationStatus == .active)

        let integrated = try await Self.probe(session, harness, tag: "kite")
        #expect(integrated == expected)
        #expect(integrated["kite"]?.trimmingCharacters(in: .whitespacesAndNewlines) == "0")
        try await Self.exit(session)
        let history = try String(contentsOf: harness.historyFile, encoding: .utf8)
        #expect(history.contains("echo hi") && history.contains("false"))
        #expect(!FileManager.default.fileExists(atPath: harness.wrapper.appending(path: ".zsh_history")
                .path(percentEncoded: false)))
    }

    @Test func swiftTermReportsTheSameCommands() async throws {
        let harness = try ZshIntegrationHarness(.unset)
        defer { harness.remove() }
        let setup = try await ShellIntegrationInstaller().install(into: harness.wrapper)
        let session = try TerminalTestSupport.makeSession(harness.configuration(shellIntegration: setup))
        defer { session.terminate() }
        let commands = Commands()
        session.onShellCommand = { commands.all.append($0) }
        try session.start()
        let active = try await TerminalTestSupport.waitUntil { session.shellIntegrationStatus == .active }
        try #require(active)
        session.terminalView.send(txt: "echo hi\rfalse\r echo secret\recho 'one\rtwo'\r")
        let reported = try await TerminalTestSupport.waitUntil { commands.all.count >= 3 }
        try #require(reported, "commands: \(commands.all.map(\.text))")
        #expect(commands.all.map(\.text) == ["echo hi", "false", Self.twoLineCommand])
        #expect(commands.all.map(\.exitStatus) == [0, 1, 0])
        #expect(session.shellPromptRecords().map(\.exitStatus).prefix(3) == [0, 1, 0])
    }
}
