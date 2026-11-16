import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// A startup command typed at the first prompt of a real shell, on both engines, with zsh and bash from the system
/// (`StartupCommandHarness`: no developer shell file is read; `claude` is a stand-in).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct StartupCommandSessionTests {
    private static let followUp = "echo follow-$((20+3))"
    private static let followUpOutput = "follow-23"

    /// The shell still runs after the command ended, and a typed line runs in it.
    private func expectUsableShell(_ harness: StartupCommandHarness) async throws {
        #expect(harness.exitStatus == nil)
        harness.typeLine(Self.followUp)
        #expect(try await harness.waitForScreen(Self.followUpOutput))
        #expect(harness.exitStatus == nil)
    }

    @Test(arguments: StartupCommandEngine.allCases, StartupCommandShell.allCases)
    func theCommandRunsInTheConfiguredFolder(engine: StartupCommandEngine, shell: StartupCommandShell) async throws {
        let harness = try StartupCommandHarness(engine: engine, shell: shell, startupCommand: "pwd -P > where.txt")
        defer { harness.tearDown() }
        try await harness.start()
        let contents = try await harness.waitForProjectFile("where.txt")
        let physicalProject = try TerminalTestSupport.physicalPath(of: harness.project)
        #expect(contents == physicalProject + "\n")
    }

    @Test(arguments: StartupCommandEngine.allCases, StartupCommandShell.allCases)
    func whileTheToolRunsItIsDetectedAndCtrlCReturnsToTheSameShell(
        engine: StartupCommandEngine,
        shell: StartupCommandShell
    ) async throws {
        let harness = try StartupCommandHarness(engine: engine, shell: shell, startupCommand: "claude 30")
        defer { harness.tearDown() }
        try await harness.start()
        #expect(try await harness.waitForActivity { activity in
            guard case let .running(names, includesClaude, _) = activity else {
                return false
            }
            return includesClaude && names.contains("claude")
        })
        harness.typeControlC()
        #expect(try await harness.waitForActivity { $0 == .idle })
        try await expectUsableShell(harness)
    }

    @Test(arguments: StartupCommandEngine.allCases, StartupCommandShell.allCases)
    func whenTheToolExitsTheTabIsTheSameShell(
        engine: StartupCommandEngine,
        shell: StartupCommandShell
    ) async throws {
        let command = "claude 0 && echo after-$((40+2))"
        let harness = try StartupCommandHarness(engine: engine, shell: shell, startupCommand: command)
        defer { harness.tearDown() }
        try await harness.start()
        #expect(try await harness.waitForScreen("after-42"))
        try await expectUsableShell(harness)
    }

    @Test(arguments: StartupCommandEngine.allCases, StartupCommandShell.allCases)
    func aCommandThatDoesNotExistLeavesAUsableShell(
        engine: StartupCommandEngine,
        shell: StartupCommandShell
    ) async throws {
        let name = "kite-no-such-tool-zz"
        let harness = try StartupCommandHarness(engine: engine, shell: shell, startupCommand: name)
        defer { harness.tearDown() }
        try await harness.start()
        #expect(try await harness.waitForScreen("not found"))
        try await expectUsableShell(harness)
    }

    @Test(arguments: StartupCommandEngine.allCases, StartupCommandShell.allCases)
    func aStartupThatPrintsThenWaitsStillRunsTheCommandOnce(
        engine: StartupCommandEngine,
        shell: StartupCommandShell
    ) async throws {
        let harness = try StartupCommandHarness(
            engine: engine, shell: shell, startupCommand: "echo ran >> runs.txt",
            startupFileLines: ["echo kite-banner", "sleep 1"]
        )
        defer { harness.tearDown() }
        try await harness.start()
        let first = try await harness.waitForProjectFile("runs.txt")
        #expect(first == "ran\n")
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(try harness.projectFile("runs.txt") == "ran\n")
        try await expectUsableShell(harness)
    }

    @Test(arguments: StartupCommandEngine.allCases, StartupCommandShell.allCases)
    func theScreenShowsTheCommandOnceAfterThePromptAndItIsNotUserInput(
        engine: StartupCommandEngine,
        shell: StartupCommandShell
    ) async throws {
        let command = "echo shown-$((40+2))"
        let harness = try StartupCommandHarness(engine: engine, shell: shell, startupCommand: command)
        defer { harness.tearDown() }
        try await harness.start()
        #expect(try await harness.waitForScreen("shown-42"))
        let screen = harness.screen
        #expect(screen.components(separatedBy: command).count == 2, "the command text appears exactly once")
        #expect(screen.contains(StartupCommandHarness.prompt + command))
        #expect(harness.userInputCount == 0, "the typed command is not the user typing")
    }

    @Test(arguments: StartupCommandEngine.allCases)
    func terminateBeforeDeliveryNeverTypesTheCommand(engine: StartupCommandEngine) async throws {
        let harness = try StartupCommandHarness(engine: engine, shell: .zsh, startupCommand: "echo ran > ran.txt")
        defer { harness.tearDown() }
        try await harness.start()
        harness.terminate()
        #expect(!harness.isCommandPending)
        #expect(try await harness.waitForExit())
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(try harness.projectFile("ran.txt") == nil)
    }

    @Test(arguments: StartupCommandEngine.allCases)
    func aShellThatExitsFirstForgetsTheCommand(engine: StartupCommandEngine) async throws {
        let harness = try StartupCommandHarness(
            engine: engine, shell: .zsh, startupCommand: "echo ran > ran.txt", startupFileLines: ["exit 7"]
        )
        defer { harness.tearDown() }
        try harness.startWithoutWaiting()
        #expect(try await harness.waitForExit())
        #expect(harness.exitStatus == .exited(7))
        #expect(!harness.isCommandPending)
    }

    /// The user's keys reach the shell before the command would: it is forgotten, so the two never run together on one
    /// line, and the tab stays a plain shell that runs what the user typed. `sleep` holds the first prompt back so the
    /// keys always come first.
    @Test(arguments: StartupCommandEngine.allCases)
    func userInputBeforeDeliveryForgetsTheCommand(engine: StartupCommandEngine) async throws {
        let harness = try StartupCommandHarness(
            engine: engine, shell: .zsh, startupCommand: "echo ran > ran.txt", startupFileLines: ["sleep 1"]
        )
        defer { harness.tearDown() }
        try await harness.start()
        #expect(harness.isCommandPending)
        harness.typeLine("echo typed > typed.txt")
        #expect(!harness.isCommandPending)
        #expect(harness.userInputCount == 1)
        #expect(try await harness.waitForProjectFile("typed.txt") == "typed\n")
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(try harness.projectFile("ran.txt") == nil)
        #expect(harness.exitStatus == nil)
    }

    @Test(arguments: StartupCommandEngine.allCases)
    func withoutACommandNothingIsTyped(engine: StartupCommandEngine) async throws {
        let harness = try StartupCommandHarness(engine: engine, shell: .zsh, startupCommand: nil)
        defer { harness.tearDown() }
        try await harness.start()
        #expect(!harness.isCommandPending)
        #expect(try await harness.waitForScreen(StartupCommandHarness.prompt))
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(harness.userInputCount == 0)
        #expect(harness.exitStatus == nil)
    }
}
