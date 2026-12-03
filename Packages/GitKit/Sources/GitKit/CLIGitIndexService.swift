import CoreKit
import Foundation

/// `GitIndexManaging` backed by `git add`, `restore`, `reset`, `rm --cached` and `clean`.
/// All are write commands with literal pathspecs; per-path commands read their paths from stdin as NUL-terminated
/// exact bytes, except `git clean`, which has no `--pathspec-from-file` and takes them as (UTF-8) arguments.
public struct CLIGitIndexService: GitIndexManaging {
    static let addSubcommand = "add"
    static let addAllArguments = ["-A"]
    static let restoreSubcommand = "restore"
    static let stagedOption = "--staged"
    static let worktreeOption = "--worktree"
    static let resetSubcommand = "reset"
    static let quietOption = "-q"
    static let removeSubcommand = "rm"
    static let removeCachedAllArguments = ["--cached", "-r", "-q", "--ignore-unmatch", "--", "."]
    static let restoreStagedAllArguments = ["--staged", "--", "."]
    static let cleanSubcommand = "clean"
    /// Never `-x` (ignored files), `-d` (directories) or `-ff` (nested repositories).
    static let cleanArguments = ["-f", "-q", "--"]

    private var commands: GitCommandRunner
    private let cleanMaxPaths: Int
    private let cleanMaxBytes: Int

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) {
        self.init(
            runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory,
            cleanMaxPaths: GitKitLimits.cleanMaxPathsPerBatch, cleanMaxBytes: GitKitLimits.cleanMaxArgumentBytesPerBatch
        )
    }

    /// Tests pass small limits to exercise `git clean` batching.
    init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory,
        cleanMaxPaths: Int,
        cleanMaxBytes: Int
    ) {
        commands = GitCommandRunner(
            runner: runner, locator: locator, environment: environment,
            logger: loggerFactory.logger(for: .gitKit)
        )
        self.cleanMaxPaths = cleanMaxPaths
        self.cleanMaxBytes = cleanMaxBytes
    }

    public func withoutRepositoryHooks() -> any GitIndexManaging {
        var copy = self
        copy.commands = commands.withoutRepositoryHooks()
        return copy
    }

    public func stage(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError) {
        guard !paths.isEmpty else { return }
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        try await write(Self.addSubcommand, GitPathspecs.fromStandardInputArguments, paths: paths, in: root)
    }

    public func unstage(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError) {
        guard !paths.isEmpty else { return }
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        if try await GitRefQueries(commands: commands).isHeadUnborn(in: root) {
            let arguments = [Self.quietOption] + GitPathspecs.fromStandardInputArguments
            try await write(Self.resetSubcommand, arguments, paths: paths, in: root)
        } else {
            let arguments = [Self.stagedOption] + GitPathspecs.fromStandardInputArguments
            try await write(Self.restoreSubcommand, arguments, paths: paths, in: root)
        }
    }

    public func stageAll(in repository: URL) async throws(GitError) {
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        try await write(Self.addSubcommand, Self.addAllArguments, paths: nil, in: root)
    }

    /// Never a bare `git reset`, which would also clear a merge in progress.
    public func unstageAll(in repository: URL) async throws(GitError) {
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        if try await GitRefQueries(commands: commands).isHeadUnborn(in: root) {
            try await write(Self.removeSubcommand, Self.removeCachedAllArguments, paths: nil, in: root)
        } else {
            try await write(Self.restoreSubcommand, Self.restoreStagedAllArguments, paths: nil, in: root)
        }
    }

    public func discardWorktreeChangesDestructively(
        _ paths: [GitRepositoryPath],
        in repository: URL
    ) async throws(GitError) {
        guard !paths.isEmpty else { return }
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        let arguments = [Self.worktreeOption] + GitPathspecs.fromStandardInputArguments
        try await write(Self.restoreSubcommand, arguments, paths: paths, in: root)
    }

    public func deleteUntrackedFilesDestructively(
        _ paths: [GitRepositoryPath],
        in repository: URL
    ) async throws(GitError) {
        guard !paths.isEmpty else { return }
        var arguments: [String] = []
        for path in paths {
            try arguments.append(GitPathspecs.commandLineArgument(path))
        }
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        for batch in ArgumentBatcher.batches(arguments, maxCount: cleanMaxPaths, maxBytes: cleanMaxBytes) {
            let result = try await commands.run(
                Self.cleanSubcommand, arguments: Self.cleanArguments + batch, in: root,
                timeout: GitKitTiming.cleanTimeout, readOnly: false, literalPathspecs: true
            )
            guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        }
    }

    /// Runs one index-updating write command; `paths` (when given) go to stdin as NUL-terminated exact bytes.
    private func write(
        _ subcommand: String,
        _ arguments: [String],
        paths: [GitRepositoryPath]?,
        in root: URL
    ) async throws(GitError) {
        let result = try await commands.run(
            subcommand, arguments: arguments, in: root, standardInput: paths.map(GitPathspecs.standardInput),
            timeout: GitKitTiming.indexUpdateTimeout, readOnly: false, literalPathspecs: true,
            runsRepositoryHooks: true
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
    }
}
