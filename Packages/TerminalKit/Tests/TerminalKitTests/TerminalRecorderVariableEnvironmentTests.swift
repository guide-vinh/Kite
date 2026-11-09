import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The terminal recorder's folder variable (brief T16, Fix round 1 F1) never reaches the user's shell, in any build:
/// the environment builder removes it whatever its source, and a real child started with the environment a Kite
/// session builds does not see it. Synthetic values only; nothing is printed.
@Suite(.timeLimit(ObservedChange.hangGuard))
struct TerminalRecorderVariableEnvironmentTests {
    private static let recorderVariable = "KITE_TERMREC_DIR"
    private static let recorderFolder = "/Users/jane/recordings"
    /// A variable that must pass through, so the child's `env` output is known to contain the captured variables.
    private static let sentinel = "JANE_EXAMPLE_SENTINEL"
    private static let sentinelValue = "present"
    private static let doneMarker = "kite-env-done"
    private static let usLocale = Locale(identifier: "en_US")
    private static let installedLocales = POSIXLocaleAvailability { _ in true }

    @Test func builderRemovesTheVariableFromTheShellEnvironment() {
        let shellVariables = [Self.recorderVariable: Self.recorderFolder, Self.sentinel: Self.sentinelValue]
        let variables = TerminalEnvironmentBuilder.variables(
            shellVariables: shellVariables, overrides: [:], locale: Self.usLocale,
            localeAvailability: Self.installedLocales
        )
        #expect(variables[Self.recorderVariable] == nil)
        #expect(variables[Self.sentinel] == Self.sentinelValue)
        let entries = TerminalEnvironmentBuilder.entries(
            shellVariables: shellVariables, overrides: [:], locale: Self.usLocale,
            localeAvailability: Self.installedLocales
        )
        #expect(!entries.contains { $0.hasPrefix(Self.recorderVariable + "=") })
    }

    @Test func builderRemovesTheVariableFromOverrides() {
        let variables = TerminalEnvironmentBuilder.variables(
            shellVariables: [:], overrides: [Self.recorderVariable: Self.recorderFolder], locale: Self.usLocale,
            localeAvailability: Self.installedLocales
        )
        #expect(variables[Self.recorderVariable] == nil)
    }

    @Test func childOfAKiteSessionEnvironmentDoesNotSeeTheVariable() async throws {
        let directory = try await TerminalTestSupport.makeTemporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: directory)
        } // Best effort: a leftover temp dir is harmless.
        let environment = try await Self.sessionEnvironment(in: directory)
        #expect(environment[Self.recorderVariable] == nil)
        let shell = try await TerminalTestSupport.systemShell()
        let request = PTYSpawnRequest(
            executable: shell,
            arguments: ["sh", "-c", "env; printf '%s\\n' \(Self.doneMarker)"],
            environment: environment,
            workingDirectory: directory
        )
        let recorder = PseudoTerminalRecorder()
        try await recorder.runAwaitingExit(request) { _ in
            try #require(await recorder.awaitOutput(Self.doneMarker))
        }
        let output = recorder.output
        #expect(output.contains(Self.sentinel + "=" + Self.sentinelValue))
        #expect(!output.contains(Self.recorderVariable))
    }

    /// The environment a Kite session (not started) passes to `PseudoTerminal` when its captured shell environment
    /// contains the recorder variable.
    @MainActor
    private static func sessionEnvironment(in directory: URL) throws -> [String: String] {
        let isolated = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        var variables = isolated.shellEnvironment.variables
        variables[recorderVariable] = recorderFolder
        variables[sentinel] = sentinelValue
        let configuration = TerminalConfiguration(
            workingDirectory: directory,
            shellEnvironment: ShellEnvironment(
                shell: isolated.shellEnvironment.shell, variables: variables, source: .loginShell
            ),
            fontName: isolated.fontName,
            fontSize: isolated.fontSize,
            environmentOverrides: isolated.environmentOverrides
        )
        return KiteSessionTestSupport.makeSession(configuration).environment
    }
}
