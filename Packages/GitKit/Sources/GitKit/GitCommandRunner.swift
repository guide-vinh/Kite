import CoreKit
import Foundation
import os

/// Runs one git command: locates git, builds its environment, runs it through the injected `ProcessRunner`.
/// Logs only the subcommand name and the exit status — never paths, arguments, environment or output.
struct GitCommandRunner: Sendable {
    static let executableName = "git"
    /// Placed before every subcommand. `core.fsmonitor` set in a repository's own config names a command that
    /// `git status` runs as a hook; opening a folder must never run a command the folder configures.
    static let fsmonitorOptions = ["-c", "core.fsmonitor=false"]
    /// The null device: git looks for each hook as `<hooksPath>/<hook name>`, which can never exist under it.
    static let disabledHooksPath = "/dev/null"
    /// Placed before every command Kite runs on its own: `core.hooksPath` pointing at nothing, so no hook in
    /// `.git/hooks` or under a repository-set `core.hooksPath` runs (e.g. `post-index-change` on the snapshot's
    /// `git add`, `reference-transaction`). `-c` also reaches the git processes started in submodules
    /// (`GIT_CONFIG_PARAMETERS`).
    static let hooksDisabledOptions = ["-c", "core.hooksPath=" + disabledHooksPath]
    /// The options of a command Kite runs on its own (the default).
    static let globalOptions = fsmonitorOptions + hooksDisabledOptions
    /// Global option for commands that take pathspecs: every pathspec is a literal path, so `*`, `?`, `[` and a
    /// leading `:` in a file name never match other files.
    static let literalPathspecsOption = "--literal-pathspecs"
    /// Added when an argument is non-ASCII. Foundation hands argv to git decomposed (NFD) on macOS; with this, git
    /// converts the arguments back to precomposed (NFC) form, as a macOS terminal would pass them, so a typed file or
    /// branch name reaches the NFC path / ref even in a repository whose own config sets it to `false` (`git init`
    /// on macOS writes `true`). Consequence: a path or ref stored decomposed (NFD) cannot be named on the command line.
    static let precomposeOptions = ["-c", "core.precomposeunicode=true"]

    private let runner: any ProcessRunner
    private let locator: any ExecutableLocating
    private let environment: ShellEnvironment
    private let logger: Logger
    /// Set by `withoutRepositoryHooks()`: even a `runsRepositoryHooks: true` call gets `hooksDisabledOptions`.
    private var repositoryHooksDisabled = false

    init(runner: any ProcessRunner, locator: any ExecutableLocating, environment: ShellEnvironment, logger: Logger) {
        self.runner = runner
        self.locator = locator
        self.environment = environment
        self.logger = logger
    }

    /// The same runner, but no call runs repository hooks: the user chose "Run Without Repository Hooks" in the trust
    /// step for a repository whose only own code is hooks.
    func withoutRepositoryHooks() -> GitCommandRunner {
        var copy = self
        copy.repositoryHooksDisabled = true
        return copy
    }

    /// The `GIT_CONFIG_COUNT` entries the user's own environment passes to git (0 when unset or not a number);
    /// `RepositoryFilterGuard` numbers its overrides after them.
    var inheritedConfigCount: Int {
        environment.variables[GitFilterConfig.countVariable].flatMap { Int($0) } ?? 0
    }

    /// Runs `git <globalOptions> <subcommand> <arguments...>` in `directory`, feeding `standardInput` (`nil`: null
    /// device). A non-zero exit is returned, not thrown. `outputLimit` bounds the stdout bytes held (`nil`: none), see
    /// `ProcessRunner.run(...outputLimit:)`. `readOnly: false` marks a command that writes (no `GIT_OPTIONAL_LOCKS=0`,
    /// see `GitEnvironment`); `literalPathspecs` adds `literalPathspecsOption` before the subcommand.
    /// `extraEnvironment` is merged on top of `GitEnvironment.variables` (e.g. `GIT_INDEX_FILE` for a snapshot's
    /// private index). `runsRepositoryHooks: true` is only for a command the user starts explicitly (commit, stage,
    /// discard, switch, stash, worktree add/remove), which runs the repository's hooks as git in a terminal would;
    /// every other command gets `hooksDisabledOptions`.
    /// - Throws: `.gitNotFound` (the runner is not called) or `.processFailed`.
    func run(
        _ subcommand: String,
        arguments: [String],
        in directory: URL,
        standardInput: Data? = nil,
        timeout: Duration,
        outputLimit: Int? = nil,
        readOnly: Bool = true,
        literalPathspecs: Bool = false,
        runsRepositoryHooks: Bool = false,
        extraEnvironment: [String: String] = [:]
    ) async throws(GitError) -> ProcessResult {
        guard let git = locator.locate(Self.executableName, in: environment) else {
            logger.error("git executable not found on PATH")
            throw .gitNotFound
        }
        let result: ProcessResult
        let started = ContinuousClock.now
        logger.log(level: GitCommandTrace.level, "git \(subcommand, privacy: .public) started")
        do {
            result = try await runner.run(
                executable: git,
                arguments: Self.arguments(
                    subcommand, arguments, literalPathspecs: literalPathspecs,
                    runsRepositoryHooks: runsRepositoryHooks && !repositoryHooksDisabled
                ),
                environment: GitEnvironment.variables(from: environment, readOnly: readOnly)
                    .merging(extraEnvironment) { _, extra in extra },
                currentDirectory: directory,
                standardInput: standardInput,
                timeout: timeout,
                outputLimit: outputLimit
            )
        } catch {
            logFailure(subcommand, error, since: started)
            throw .processFailed(error)
        }
        logFinished(subcommand, result, since: started)
        return result
    }

    private func logFailure(_ subcommand: String, _ error: ProcessError, since started: ContinuousClock.Instant) {
        let elapsed = GitCommandTrace.milliseconds(ContinuousClock.now - started)
        logger.error("""
            git \(subcommand, privacy: .public) could not be run after \
            \(elapsed, format: .fixed(precision: 0), privacy: .public) ms: \(Self.reason(error), privacy: .public)
            """)
    }

    private func logFinished(_ subcommand: String, _ result: ProcessResult, since started: ContinuousClock.Instant) {
        let status = String(describing: result.status)
        let elapsed = GitCommandTrace.milliseconds(ContinuousClock.now - started)
        logger.log(level: GitCommandTrace.level, """
            git \(subcommand, privacy: .public) finished: \(status, privacy: .public) in \
            \(elapsed, format: .fixed(precision: 0), privacy: .public) ms
            """)
    }

    /// The kind of a runner failure, without the executable's path or any detail that could hold one.
    static func reason(_ error: ProcessError) -> String {
        switch error {
        case .timedOut: "timed out"
        case .cancelled: "cancelled"
        case .launchFailed: "launch failed"
        }
    }

    /// `<globalOptions> [<precomposeOptions>] [--literal-pathspecs] <subcommand> <arguments...>` (`fsmonitorOptions`
    /// in place of `globalOptions` when `runsRepositoryHooks`); the precompose options only when an argument has a
    /// non-ASCII scalar.
    static func arguments(
        _ subcommand: String,
        _ arguments: [String],
        literalPathspecs: Bool,
        runsRepositoryHooks: Bool = false
    ) -> [String] {
        let precompose = arguments.contains { !$0.unicodeScalars.allSatisfy(\.isASCII) } ? precomposeOptions : []
        let options = runsRepositoryHooks ? fsmonitorOptions : globalOptions
        return options + precompose + (literalPathspecs ? [literalPathspecsOption] : []) + [subcommand] + arguments
    }
}
