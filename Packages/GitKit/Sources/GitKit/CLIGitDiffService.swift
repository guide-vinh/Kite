import CoreKit
import Foundation

/// `GitDiffProviding` backed by `git diff` (tracked files) and `git diff --no-index` (untracked files).
/// Paths go on the command line, so they must be valid UTF-8 (`.unsupportedPath` otherwise); pathspecs are literal.
public struct CLIGitDiffService: GitDiffProviding {
    static let subcommand = "diff"
    static let commonArguments = ["--no-color", "--no-ext-diff", "--no-textconv"]
    static let trackedArguments = commonArguments + ["--find-renames", "--submodule=short"]
    static let cachedOption = "--cached"
    static let noIndexOption = "--no-index"
    static let endOfOptions = "--"
    /// Git's documented token for "no file" on one side of `git diff --no-index` (see `git help diff`); git handles
    /// it itself, so the untracked file is shown as entirely added. It is not a path Kite reads or depends on.
    static let noFileToken = "/dev/null"
    /// `git diff --no-index` exits 1 when the inputs differ (always, for an untracked file with content).
    static let differencesExitCode: Int32 = 1
    /// `git ls-files --unmerged -z -- <path>`: prints the path's conflict stages, nothing when it is not conflicted.
    /// Asked before a tracked diff because `git diff --cached` of a conflicted path prints a human-readable notice
    /// instead of a patch.
    static let lsFilesSubcommand = "ls-files"
    static let unmergedArguments = ["--unmerged", "-z"]

    private let commands: GitCommandRunner
    private let maxOutputBytes: Int
    private let maxLines: Int

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) {
        self.init(
            runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory,
            maxOutputBytes: GitKitLimits.diffMaxOutputBytes, maxLines: GitKitLimits.diffMaxLines
        )
    }

    /// Tests pass small limits to exercise `.tooLarge`.
    init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory,
        maxOutputBytes: Int,
        maxLines: Int
    ) {
        commands = GitCommandRunner(
            runner: runner, locator: locator, environment: environment,
            logger: loggerFactory.logger(for: .gitKit)
        )
        self.maxOutputBytes = maxOutputBytes
        self.maxLines = maxLines
    }

    public func diff(_ request: GitDiffRequest, in repository: URL) async throws(GitError) -> GitDiffResult {
        let arguments = try Self.arguments(for: request)
        let location = try await RepositoryProbe(commands: commands).locate(repository)
        if request.source != .untracked, try await isUnmerged(request.path, in: location.root) {
            return .unmerged
        }
        let result = try await commands.run(
            Self.subcommand, arguments: arguments, in: location.root, timeout: GitKitTiming.diffTimeout,
            outputLimit: maxOutputBytes, literalPathspecs: true
        )
        if result.isOutputTruncated {
            return .tooLarge
        }
        let differencesAllowed = request.source == .untracked
        guard result.succeeded || (differencesAllowed && result.status == .exited(Self.differencesExitCode)) else {
            throw GitFailureClassifier.error(for: result)
        }
        return try GitDiffParser(maxLines: maxLines).parse(result.standardOutput)
    }

    /// The path has conflict stages in the index (non-empty `ls-files --unmerged` output). Only the exit status and
    /// whether stdout is empty are used; the output is not parsed.
    private func isUnmerged(_ path: GitRepositoryPath, in root: URL) async throws(GitError) -> Bool {
        let result = try await commands.run(
            Self.lsFilesSubcommand,
            arguments: Self.unmergedArguments + [Self.endOfOptions, Self.commandLinePath(path)],
            in: root, timeout: GitKitTiming.unmergedQueryTimeout, literalPathspecs: true
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return !result.standardOutput.isEmpty
    }

    /// The `git diff` arguments for `request` (after the subcommand).
    static func arguments(for request: GitDiffRequest) throws(GitError) -> [String] {
        let path = try commandLinePath(request.path)
        switch request.source {
        case .untracked:
            return [noIndexOption] + commonArguments + [endOfOptions, noFileToken, path]
        case .unstaged, .staged:
            var arguments = trackedArguments
            if request.source == .staged {
                arguments.append(cachedOption)
            }
            arguments += [endOfOptions, path]
            if let original = request.originalPath {
                try arguments.append(commandLinePath(original))
            }
            return arguments
        }
    }

    private static func commandLinePath(_ path: GitRepositoryPath) throws(GitError) -> String {
        try GitPathspecs.commandLineArgument(path)
    }
}
