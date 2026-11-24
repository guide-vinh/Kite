import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Brief 49 fix round 2, S3: the zsh startup paths where a wrapper leak would hide, each in a real zsh on a real PTY
/// against zsh without Kite in the same temp `HOME` (`ZshIntegrationHarness`): `unsetopt RCS` in the user's
/// `.zshenv` or `.zprofile` (startup ends early: no hooks, status stays `.waiting`), `setopt NO_GLOBAL_RCS` (no
/// `/etc/zshrc`, so no `HISTFILE` to fix), a `.zshenv` that unsets `ZDOTDIR` partway, and a nested `zsh -i` started
/// from the integrated shell (no hooks, no marks). Each compares the probe (child zsh, `setopt`, `ZDOTDIR`,
/// `HISTFILE`, prompt and history variables, `KITE_` count) with the plain session.
@MainActor
@Suite(.serialized, .timeLimit(ObservedChange.hangGuard))
struct ZshStartupCaseHostedTests {
    @MainActor
    private final class Commands {
        var all: [ShellCommand] = []
    }

    /// One startup case: where the user's files are, what they add, and what the integration does then.
    struct StartupCase: Sendable, CustomTestStringConvertible {
        let name: String
        let dotDirectory: ZshIntegrationHarness.UserDotDirectory
        let extraLines: [String: String]
        /// The user files zsh reads (each appends its name to `order`).
        let order: [String]
        /// False when startup ends before the wrapper's `.zshrc`: no hooks, no commands.
        let hooksInstalled: Bool

        var testDescription: String {
            name
        }
    }

    private nonisolated static let prompt = "PROMPT='\(ZshIntegrationHarness.prompt)'"

    nonisolated static let cases = [
        StartupCase(
            name: "unsetopt RCS in .zshenv", dotDirectory: .unset,
            extraLines: ["zshenv": "unsetopt RCS\n" + prompt], order: ["zshenv"], hooksInstalled: false
        ),
        StartupCase(
            name: "unsetopt RCS in .zprofile", dotDirectory: .spawnEnvironment,
            extraLines: ["zprofile": "unsetopt RCS\n" + prompt], order: ["zshenv", "zprofile"], hooksInstalled: false
        ),
        StartupCase(
            name: "setopt NO_GLOBAL_RCS", dotDirectory: .unset, extraLines: ["zshenv": "setopt NO_GLOBAL_RCS"],
            order: ZshIntegrationHarness.startupFiles, hooksInstalled: true
        ),
        StartupCase(
            name: ".zshenv unsets ZDOTDIR", dotDirectory: .unsetByZshenv, extraLines: [:],
            order: ZshIntegrationHarness.startupFiles, hooksInstalled: true
        ),
    ]

    private static func start(
        _ harness: ZshIntegrationHarness, setup: ShellIntegrationSetup?, commands: Commands
    ) async throws -> KiteTerminalSession {
        let session = try KiteSessionTestSupport.makeSession(harness.configuration(shellIntegration: setup))
        session.onShellCommand = { commands.all.append($0) }
        try await KiteSessionTestSupport.startAndWait(session)
        let prompted = try await KiteSessionTestSupport.waitForScreen(ZshIntegrationHarness.prompt, in: session)
        try #require(prompted, "no prompt: \(KiteSessionTestSupport.screenText(of: session))")
        return session
    }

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

    @Test(arguments: cases)
    func theIntegratedShellLooksLikeThePlainOne(_ startup: StartupCase) async throws {
        let harness = try ZshIntegrationHarness(startup.dotDirectory, extraLines: startup.extraLines)
        defer { harness.remove() }
        let setup = try await ShellIntegrationInstaller().install(into: harness.wrapper)

        let plain = try await Self.start(harness, setup: nil, commands: Commands())
        #expect(try harness.takeOrder() == startup.order)
        let expected = try await Self.probe(plain, harness, tag: "plain")
        try await Self.exit(plain)
        _ = try harness.takeOrder() // the probe's child `zsh -c` read the user's .zshenv once more

        let commands = Commands()
        let session = try await Self.start(harness, setup: setup, commands: commands)
        #expect(try harness.takeOrder() == startup.order)
        let integrated = try await Self.probe(session, harness, tag: "kite")
        #expect(integrated == expected)
        #expect(integrated["kite"]?.trimmingCharacters(in: .whitespacesAndNewlines) == "0")
        KiteSessionTestSupport.type("false", into: session)
        if startup.hooksInstalled {
            let reported = try await TerminalTestSupport.waitUntil { commands.all.count >= 2 }
            try #require(reported, "commands: \(commands.all.map(\.text))")
            #expect(commands.all.last?.text == "false")
            #expect(commands.all.last?.exitStatus == 1)
            #expect(session.shellIntegrationStatus == .active)
        } else {
            try await Self.exit(session)
            #expect(commands.all.isEmpty, "no hooks: nothing is reported")
            #expect(session.shellIntegrationStatus == .waiting)
            #expect(session.shellPromptRecords().isEmpty, "no marks at all")
            return
        }
        try await Self.exit(session)
    }

    /// Starts `zsh -i` in `session`, probes inside it as `tag`, and leaves it with `exit`.
    private static func nestedProbe(_ session: KiteTerminalSession, _ harness: ZshIntegrationHarness, tag: String)
        async throws -> [String: String]
    {
        _ = try harness.takeOrder()
        KiteSessionTestSupport.type("zsh -i", into: session)
        let started = try await TerminalTestSupport.waitUntil { harness.order() == ["zshenv", "zshrc"] }
        try #require(started, "nested zsh did not start: \(harness.order())")
        let results = try await probe(session, harness, tag: tag)
        KiteSessionTestSupport.type("false", into: session)
        KiteSessionTestSupport.type("exit", into: session)
        return results
    }

    @Test func aNestedInteractiveZshGetsNoHooksAndSendsNoMarks() async throws {
        let harness = try ZshIntegrationHarness(.unset)
        defer { harness.remove() }
        let setup = try await ShellIntegrationInstaller().install(into: harness.wrapper)

        let plain = try await Self.start(harness, setup: nil, commands: Commands())
        let expected = try await Self.nestedProbe(plain, harness, tag: "plain")
        try await Self.exit(plain)

        let commands = Commands()
        let session = try await Self.start(harness, setup: setup, commands: commands)
        let promptsBefore = session.shellPromptRecords().count
        let nested = try await Self.nestedProbe(session, harness, tag: "kite")
        #expect(nested == expected)
        #expect(nested["kite"]?.trimmingCharacters(in: .whitespacesAndNewlines) == "0")
        let back = try await TerminalTestSupport.waitUntil { !commands.all.isEmpty }
        try #require(back, "the outer shell did not report the nested zsh")
        let reprompted = try await TerminalTestSupport.waitUntil {
            session.shellPromptRecords().count > promptsBefore
        }
        try #require(reprompted)
        #expect(commands.all.map(\.text) == ["zsh -i"], "nothing typed inside the nested zsh is reported")
        #expect(session.shellPromptRecords().count == promptsBefore + 1, "the nested prompts carry no marks")
        try await Self.exit(session)
    }
}
