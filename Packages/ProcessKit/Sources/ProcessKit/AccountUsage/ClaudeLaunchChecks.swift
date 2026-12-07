import ClaudeStatusLine
import CoreKit
import Foundation

/// Whether a `claude` line Kite types may carry `--settings`: the installed Claude Code is new enough, the user's shell
/// does not turn `claude` into something with settings of its own, and the recorder runs on this Mac. Each check is one
/// short process; any doubt is a no.
struct ClaudeLaunchChecks: Sendable {
    static let versionArguments = ["--version"]
    /// Prints the alias and the function named `claude`, if any. Fish keeps aliases as functions.
    static let definitionCommands = [
        "zsh": "alias claude; typeset -f claude; true",
        "bash": "alias claude 2>/dev/null; typeset -f claude; true",
        "fish": "functions claude; true",
    ]
    /// In a definition: the user's own `--settings` or `--setting-sources` (Kite's would replace the first), or another
    /// `claude` by its path (not the one whose version was checked).
    static let refusedInDefinition = ["--setting", "/claude"]

    let runner: any ProcessRunner
    let locator: any ExecutableLocating
    let recorder: URL
    var timeout = ProcessKitTiming.claudeLaunchCheckTimeout

    func pass(in environment: ShellEnvironment) async -> Bool {
        async let version = isNewEnough(in: environment)
        async let definition = isPlainCommand(in: environment)
        async let recorder = recorderRuns(in: environment)
        let answers = await [version, definition, recorder]
        return answers.allSatisfy(\.self)
    }

    private func isNewEnough(in environment: ShellEnvironment) async -> Bool {
        guard let claude = locator.locate(AgentToolKind.claude.command, in: environment),
              let output = await output(
                  of: claude, Self.versionArguments, in: environment, limit: ProcessKitLimits.claudeVersionOutputBytes
              ),
              let version = ClaudeCodeVersion(output: output)
        else {
            return false
        }
        return version >= .minimum
    }

    private func isPlainCommand(in environment: ShellEnvironment) async -> Bool {
        guard let shell = environment.shell, let command = Self.definitionCommands[shell.lastPathComponent],
              let definition = await output(
                  of: shell, LoginShellEnvironmentProvider.shellArguments + [command], in: environment,
                  limit: ProcessKitLimits.claudeDefinitionOutputBytes
              )
        else {
            return false
        }
        return !Self.refusedInDefinition.contains(where: definition.contains)
    }

    private func recorderRuns(in environment: ShellEnvironment) async -> Bool {
        await output(
            of: recorder, [StatusLineRecorder.checkOption], in: environment,
            limit: ProcessKitLimits.claudeVersionOutputBytes
        ) != nil
    }

    /// The output of a run that exited with 0; `nil` otherwise. Never logged.
    private func output(
        of executable: URL, _ arguments: [String], in environment: ShellEnvironment, limit: Int
    ) async -> String? {
        do throws(ProcessError) {
            let result = try await runner.run(
                executable: executable, arguments: arguments, environment: environment.variables,
                currentDirectory: nil, standardInput: nil, timeout: timeout, outputLimit: limit
            )
            return result.succeeded ? String(bytes: result.standardOutput, encoding: .utf8) : nil
        } catch {
            return nil // A failed check is a no; the caller logs the outcome.
        }
    }
}
