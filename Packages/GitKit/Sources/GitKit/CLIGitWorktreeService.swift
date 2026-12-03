import CoreKit
import Foundation
import os

/// `GitWorktreeManaging` backed by the git CLI (`worktree list/add/remove`, `config`, `status`, `rev-list`).
///
/// Nothing here fetches. `git worktree add` checks out the start commit into the new folder, so it runs the
/// repository's checkout hooks (post-checkout) and filters (smudge, LFS) exactly as `git switch` does. Removal never
/// deletes a branch, never prunes and never unlocks. Logs carry no paths or branch names.
public struct CLIGitWorktreeService: GitWorktreeManaging {
    static let addArguments = ["add", "-b"]
    /// The start point of a new worktree: the current HEAD of the folder the command runs in.
    static let startPoint = "HEAD"
    static let removeArgument = "remove"
    static let forceOption = "--force"
    static let statusSubcommand = "status"
    static let statusArguments = ["--porcelain=v2", "-z", "--untracked-files=all"]

    var commands: GitCommandRunner
    let logger: Logger

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) {
        logger = loggerFactory.logger(for: .gitKit)
        commands = GitCommandRunner(runner: runner, locator: locator, environment: environment, logger: logger)
    }

    var queries: GitWorktreeQueries {
        GitWorktreeQueries(commands: commands)
    }

    var refs: GitRefQueries {
        GitRefQueries(commands: commands)
    }

    public func withoutRepositoryHooks() -> any GitWorktreeManaging {
        var copy = self
        copy.commands = commands.withoutRepositoryHooks()
        return copy
    }

    public func context(for repository: URL) async throws(GitError) -> GitWorktreeContext {
        let setup = try await queries.setup(in: repository)
        let worktrees = try await queries.list(in: repository)
        let main = worktrees[0]
        let branches = try await queries.localBranches(in: repository)
        let container = WorktreeFolders.container(for: main.path)
        let folders = WorktreeFolders.names(in: container)
        return try await GitWorktreeContext(
            mainWorktree: main.path,
            containerFolder: container,
            currentBranch: queries.headBranch(in: repository),
            isSubmodule: setup.isSubmodule,
            isBare: setup.isBare || main.isBare,
            existingBranches: branches,
            existingFolderNames: folders,
            suggestedBranch: GitBranchNameRules.suggestion(existingBranches: branches, existingFolderNames: folders),
            worktrees: worktrees
        )
    }

    public func branchNameIssues(_ name: String, in context: GitWorktreeContext) -> [GitBranchNameIssue] {
        GitBranchNameRules.issues(
            for: name, existingBranches: context.existingBranches, existingFolderNames: context.existingFolderNames
        )
    }

    public func addWorktree(branch: String, in repository: URL) async throws(GitError) -> GitWorktree {
        let context = try await context(for: repository)
        guard !context.isSubmodule else { throw .worktreeInSubmodule }
        let target = context.containerFolder
            .appendingPathComponent(GitBranchNameRules.slug(for: branch), isDirectory: true)
        try requireUsable(branch, in: context, target: target)
        guard try await !refs.isHeadUnborn(in: repository) else { throw .noCommits }
        try WorktreeFolders.createContainer(context.containerFolder)
        let result = try await commands.run(
            GitWorktreeQueries.worktreeSubcommand,
            arguments: Self.addArguments + [branch, target.path, Self.startPoint], in: repository,
            timeout: GitKitTiming.worktreeAddTimeout, readOnly: false,
            runsRepositoryHooks: true
        )
        guard result.succeeded else { throw Self.failure(result) { .worktreeAddFailed(output: $0) } }
        logger.notice("worktree added")
        if let start = context.currentBranch {
            do {
                try await queries.recordBase(start, for: branch, in: repository)
            } catch {
                logger.error("worktree base branch not recorded")
                throw .worktreeBaseNotRecorded
            }
        }
        let worktrees = try await queries.list(in: repository)
        guard let added = worktrees.first(where: { WorktreeFolders.same($0.path, target) }) else {
            throw .parseFailed(detail: "added worktree not listed")
        }
        return added
    }

    /// The pure name rules, then the target folder itself (it may exist without being listed in the container).
    private func requireUsable(_ branch: String, in context: GitWorktreeContext, target: URL) throws(GitError) {
        switch branchNameIssues(branch, in: context).first {
        case nil:
            break
        case let .branchExists(existing):
            throw .branchAlreadyExists(name: existing)
        case .folderExists:
            throw .worktreePathExists(path: target.path)
        default:
            throw .invalidBranchName(name: branch)
        }
        guard !WorktreeFolders.exists(target) else { throw .worktreePathExists(path: target.path) }
    }

    /// Like `GitFailureClassifier.switchError(for:)`: a non-zero exit carries git's capped output (display only).
    static func failure(_ result: ProcessResult, as wrap: (String) -> GitError) -> GitError {
        let general = GitFailureClassifier.error(for: result)
        guard case .exited = result.status, case .commandFailed = general else { return general }
        return wrap(GitFailureClassifier.output(of: result, maxBytes: GitKitLimits.worktreeOutputMaxBytes))
    }
}
