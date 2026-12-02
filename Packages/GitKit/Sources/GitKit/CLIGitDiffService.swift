import CoreKit
import Foundation

/// `GitDiffProviding` backed by `git diff` (tracked files and snapshot trees) and `git diff --no-index` (untracked
/// files).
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
    /// `git cat-file -s <object>`: prints the blob's size in bytes; fails when the object does not exist.
    static let catFileSubcommand = "cat-file"
    static let sizeArguments = ["-s"]
    static let headObjectPrefix = "HEAD:"
    /// Stage 0 of the index, spelled out: a bare `:<path>` would read a path such as `1:name` as stage 1 of `name`.
    static let indexObjectPrefix = ":0:"
    /// `<tree>:<path>` names the blob at `path` inside a tree.
    static let treePathSeparator = ":"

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
        if Self.readsIndex(request.source), try await isUnmerged(request.path, in: location.root) {
            return .unmerged
        }
        let filterOverrides = Self.readsWorktree(request.source)
            ? try await RepositoryFilterGuard(commands: commands).environment(for: location.root) : [:]
        let result = try await commands.run(
            Self.subcommand, arguments: arguments, in: location.root, timeout: GitKitTiming.diffTimeout,
            outputLimit: maxOutputBytes, literalPathspecs: true, extraEnvironment: filterOverrides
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

    public func sizes(_ request: GitDiffRequest, in repository: URL) async throws(GitError) -> GitDiffSizes {
        let path = try Self.commandLinePath(request.path)
        var original = path
        if let originalPath = request.originalPath {
            original = try Self.commandLinePath(originalPath)
        }
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        switch request.source {
        case .staged:
            return try await GitDiffSizes(
                old: blobSize(Self.headObjectPrefix + original, in: root),
                new: blobSize(Self.indexObjectPrefix + path, in: root)
            )
        case .unstaged:
            return try await GitDiffSizes(
                old: blobSize(Self.indexObjectPrefix + original, in: root),
                new: Self.worktreeSize(of: request.path, in: root)
            )
        case .untracked:
            return GitDiffSizes(old: nil, new: Self.worktreeSize(of: request.path, in: root))
        case let .trees(old, new):
            return try await GitDiffSizes(
                old: blobSize(old.hex + Self.treePathSeparator + original, in: root),
                new: blobSize(new.hex + Self.treePathSeparator + path, in: root)
            )
        }
    }

    /// The staged and unstaged sides compare against the index, where a conflicted path has no patch; untracked files
    /// and snapshot trees do not read the index.
    private static func readsIndex(_ source: GitDiffSource) -> Bool {
        switch source {
        case .staged, .unstaged: true
        case .untracked, .trees: false
        }
    }

    /// The size git prints for `object`; `nil` when it fails, which is how a missing side looks (the repository was
    /// located just before, so other failures are not expected, and sizes are display only).
    private func blobSize(_ object: String, in root: URL) async throws(GitError) -> Int64? {
        let result = try await commands.run(
            Self.catFileSubcommand, arguments: Self.sizeArguments + [object], in: root,
            timeout: GitKitTiming.unmergedQueryTimeout
        )
        guard result.succeeded else { return nil }
        let text = String(decoding: result.standardOutput, as: UTF8.self)
        return Int64(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The worktree file's size (a symlink's own size, as git sees it); `nil` when it is missing or not a file.
    private static func worktreeSize(of path: GitRepositoryPath, in root: URL) -> Int64? {
        let url = root.appending(path: String(decoding: path.bytes, as: UTF8.self), directoryHint: .notDirectory)
        // `try?`: a file that cannot be read has no size to show; the diff itself reports real problems.
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              attributes[.type] as? FileAttributeType != .typeDirectory
        else { return nil }
        return (attributes[.size] as? NSNumber)?.int64Value
    }

    /// The unstaged and untracked sides read worktree files, which git passes through the repository's clean filters
    /// (`RepositoryFilterGuard`); the staged side and snapshot trees compare stored objects only.
    private static func readsWorktree(_ source: GitDiffSource) -> Bool {
        switch source {
        case .unstaged, .untracked: true
        case .staged, .trees: false
        }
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
        case let .trees(old, new):
            var arguments = trackedArguments + [old.hex, new.hex, endOfOptions, path]
            if let original = request.originalPath {
                try arguments.append(commandLinePath(original))
            }
            return arguments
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
