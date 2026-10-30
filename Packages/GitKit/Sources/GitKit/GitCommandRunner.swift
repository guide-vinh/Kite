import CoreKit
import Foundation
import os

/// Runs one git command: locates git, builds its environment, runs it through the injected `ProcessRunner`.
/// Logs only the subcommand name and the exit status — never paths, arguments, environment or output.
struct GitCommandRunner: Sendable {
    static let executableName = "git"
    /// Global options placed before every subcommand. `core.fsmonitor` set in a repository's own config names a
    /// command that `git status` runs as a hook; opening a folder must never run a command the folder configures.
    static let globalOptions = ["-c", "core.fsmonitor=false"]

    private let runner: any ProcessRunner
    private let locator: any ExecutableLocating
    private let environment: ShellEnvironment
    private let logger: Logger

    init(runner: any ProcessRunner, locator: any ExecutableLocating, environment: ShellEnvironment, logger: Logger) {
        self.runner = runner
        self.locator = locator
        self.environment = environment
        self.logger = logger
    }

    /// Runs `git <globalOptions> <subcommand> <arguments...>` in `directory`, feeding `standardInput` (`nil`: null
    /// device). A non-zero exit is returned, not thrown. `outputLimit` bounds the stdout bytes held (`nil`: none), see
    /// `ProcessRunner.run(...outputLimit:)`.
    /// - Throws: `.gitNotFound` (the runner is not called) or `.processFailed`.
    func run(
        _ subcommand: String,
        arguments: [String],
        in directory: URL,
        standardInput: Data? = nil,
        timeout: Duration,
        outputLimit: Int? = nil
    ) async throws(GitError) -> ProcessResult {
        guard let git = locator.locate(Self.executableName, in: environment) else {
            logger.error("git executable not found on PATH")
            throw .gitNotFound
        }
        let result: ProcessResult
        do {
            result = try await runner.run(
                executable: git,
                arguments: Self.globalOptions + [subcommand] + arguments,
                environment: GitEnvironment.variables(from: environment, readOnly: true),
                currentDirectory: directory,
                standardInput: standardInput,
                timeout: timeout,
                outputLimit: outputLimit
            )
        } catch {
            logger.error("git \(subcommand, privacy: .public) could not be run")
            throw .processFailed(error)
        }
        let status = String(describing: result.status)
        logger.debug("git \(subcommand, privacy: .public) finished: \(status, privacy: .public)")
        return result
    }
}
