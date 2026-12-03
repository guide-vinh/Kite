import CoreKit
import Foundation
import os

/// `GitSnapshotting` backed by a private temporary index: the user's index is copied (for its stat cache) into a
/// fresh temp folder, `git add -u` and `git add` of the untracked, not ignored files update that copy through
/// `GIT_INDEX_FILE`, and `git write-tree` writes the tree. The folder is removed afterwards on every path.
///
/// Nothing else is written: no ref, commit, stash or `update-ref`, and the user's index and worktree are only read.
/// The blobs and trees are unreferenced loose objects, which git's normal gc prunes. `git add` applies only the clean
/// filters of the user's global and system config (e.g. Git LFS); the repository's own are switched off
/// (`RepositoryFilterGuard`), and no repository hook runs (`GitCommandRunner.hooksDisabledOptions`; `git add` would
/// otherwise run `post-index-change`), so a snapshot never runs a command the folder configures.
public struct CLIGitSnapshotService: GitSnapshotting {
    static let indexVariable = "GIT_INDEX_FILE"
    static let revParseSubcommand = "rev-parse"
    static let indexPathArguments = ["--path-format=absolute", "--git-path", "index"]
    static let addSubcommand = "add"
    static let addTrackedArguments = ["-u"]
    static let lsFilesSubcommand = "ls-files"
    static let untrackedArguments = ["-z", "--others", "--exclude-standard"]
    static let writeTreeSubcommand = "write-tree"
    static let diffTreeSubcommand = "diff-tree"
    static let diffTreeArguments = ["-r", "-z", "--name-status", "--find-renames", "--no-ext-diff"]
    static let lineTerminator = UInt8(ascii: "\n")

    private let commands: GitCommandRunner
    private let logger: Logger
    private let limits: GitSnapshotLimits
    private let temporaryBase: URL

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) {
        self.init(
            runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory,
            limits: .standard, temporaryBase: FileManager.default.temporaryDirectory
        )
    }

    /// Tests pass small limits and a sandbox folder for the temporary index folders.
    init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory,
        limits: GitSnapshotLimits,
        temporaryBase: URL
    ) {
        logger = loggerFactory.logger(for: .gitKit)
        commands = GitCommandRunner(runner: runner, locator: locator, environment: environment, logger: logger)
        self.limits = limits
        self.temporaryBase = temporaryBase
    }

    public func snapshot(of repository: URL) async throws(GitError) -> GitSnapshot {
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        return try await snapshot(root: root)
    }

    public func changes(since baseline: GitTreeID, in repository: URL) async throws(GitError) -> GitSessionChanges {
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        let current = try await snapshot(root: root)
        let result = try await commands.run(
            Self.diffTreeSubcommand, arguments: Self.diffTreeArguments + [baseline.hex, current.tree.hex], in: root,
            timeout: GitKitTiming.sessionDiffTreeTimeout
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        let changes = try GitNameStatusParser.parse([UInt8](result.standardOutput))
        logger.debug("session diff listed \(changes.count) changes")
        return GitSessionChanges(current: current, changes: changes)
    }

    private func snapshot(root: URL) async throws(GitError) -> GitSnapshot {
        let folder = try SnapshotIndexFolder.create(in: temporaryBase)
        defer { folder.remove(logger: logger) }
        let userIndex = try await userIndexFile(in: root)
        if FileManager.default.fileExists(atPath: userIndex.path) {
            try folder.seed(from: userIndex)
        }
        let filterOverrides = try await RepositoryFilterGuard(commands: commands).environment(for: root)
        let environment = filterOverrides.merging([Self.indexVariable: folder.indexFile.path]) { _, index in index }
        try await add(Self.addTrackedArguments, standardInput: nil, in: root, environment: environment)
        let selection = try await addUntracked(in: root, environment: environment)
        let tree = try await writeTree(in: root, environment: environment)
        return GitSnapshot(tree: tree, excluded: selection.excluded)
    }

    /// Lists, selects and adds the untracked files. An agent may delete a listed file before `git add` reads it,
    /// which fails the add; the listing and the add are then repeated, up to
    /// `GitKitLimits.snapshotUntrackedAddAttempts` times in all, and the last failure is thrown.
    private func addUntracked(
        in root: URL,
        environment: [String: String]
    ) async throws(GitError) -> UntrackedSnapshotSelection {
        var attempt = 1
        while true {
            let untracked = try await untrackedFiles(in: root, environment: environment)
            let selection = try UntrackedSnapshotSelection.select(untracked, in: root, limits: limits)
            guard !selection.included.isEmpty else { return selection }
            do {
                try await add(
                    GitPathspecs.fromStandardInputArguments,
                    standardInput: GitPathspecs.standardInput(selection.included), in: root, environment: environment
                )
                return selection
            } catch {
                guard attempt < GitKitLimits.snapshotUntrackedAddAttempts, case .commandFailed = error else {
                    throw error
                }
                logger.debug("snapshot untracked add failed; listing again")
                attempt += 1
            }
        }
    }

    /// The user's index file (`git rev-parse --git-path index`, so a linked worktree gets its own); it may not exist.
    private func userIndexFile(in root: URL) async throws(GitError) -> URL {
        let result = try await commands.run(
            Self.revParseSubcommand, arguments: Self.indexPathArguments, in: root,
            timeout: GitKitTiming.repositoryProbeTimeout
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        let path = try Self.singleLine(result.standardOutput)
        return URL(fileURLWithPath: path, isDirectory: false)
    }

    /// `git add <arguments>` into the private index; literal pathspecs.
    private func add(
        _ arguments: [String],
        standardInput: Data?,
        in root: URL,
        environment: [String: String]
    ) async throws(GitError) {
        let result = try await commands.run(
            Self.addSubcommand, arguments: arguments, in: root, standardInput: standardInput,
            timeout: GitKitTiming.snapshotAddTimeout, readOnly: false, literalPathspecs: true,
            extraEnvironment: environment
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
    }

    /// Untracked, not ignored paths (exact bytes), relative to `root`, in git's order.
    private func untrackedFiles(
        in root: URL,
        environment: [String: String]
    ) async throws(GitError) -> [GitRepositoryPath] {
        let result = try await commands.run(
            Self.lsFilesSubcommand, arguments: Self.untrackedArguments, in: root,
            timeout: GitKitTiming.lsFilesTimeout, extraEnvironment: environment
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        let entries = try PorcelainV2Framing.entries([UInt8](result.standardOutput))
        return entries.map { GitRepositoryPath(bytes: Array($0)) }
    }

    private func writeTree(in root: URL, environment: [String: String]) async throws(GitError) -> GitTreeID {
        let result = try await commands.run(
            Self.writeTreeSubcommand, arguments: [], in: root, timeout: GitKitTiming.snapshotWriteTreeTimeout,
            readOnly: false, extraEnvironment: environment
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return try GitTreeID(hex: Self.singleLine(result.standardOutput))
    }

    /// Exactly one non-empty, newline-terminated, strict UTF-8 line.
    static func singleLine(_ output: Data) throws(GitError) -> String {
        let bytes = [UInt8](output)
        guard bytes.last == lineTerminator, bytes.count > 1, !bytes.dropLast().contains(lineTerminator),
              let line = String(bytes: bytes.dropLast(), encoding: .utf8)
        else {
            throw .parseFailed(detail: "expected one output line")
        }
        return line
    }
}
