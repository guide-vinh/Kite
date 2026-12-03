import CoreKit
import Foundation

/// Base branch, removal check and guarded removal.
public extension CLIGitWorktreeService {
    func baseBranch(of worktree: URL) async throws(GitError) -> String? {
        let worktrees = try await queries.list(in: worktree)
        let record = try await record(for: worktree, in: worktrees)
        return try await base(of: record, main: worktrees[0], in: worktree)
    }

    func removalCheck(of worktree: URL) async throws(GitError) -> GitWorktreeRemovalCheck {
        let worktrees = try await queries.list(in: worktree)
        let record = try await record(for: worktree, in: worktrees)
        return try await check(record, main: worktrees[0])
    }

    func removeWorktree(at worktree: URL, consent: GitWorktreeRemovalConsent) async throws(GitError) {
        let worktrees = try await queries.list(in: worktree)
        let record = try await record(for: worktree, in: worktrees)
        let check = try await check(record, main: worktrees[0])
        guard !check.isMain else { throw .cannotRemoveMainWorktree }
        guard !check.isLocked else { throw .worktreeLocked(reason: check.lockReason) }
        // The consent must name exactly what the fresh check would lose (a tree that changed since the dialog is not
        // removed on the old consent).
        guard consent == check.requiredConsent else {
            throw .worktreeNotRemovable(
                changedFileCount: check.changedFiles.count, unmergedCommitCount: check.unmergedCommitCount
            )
        }
        // Unmerged commits stay on the branch, so only uncommitted files need `--force`.
        let force = consent == .discardingChanges ? [Self.forceOption] : []
        let result = try await commands.run(
            GitWorktreeQueries.worktreeSubcommand, arguments: [Self.removeArgument] + force + [record.path.path],
            in: worktrees[0].path, timeout: GitKitTiming.worktreeRemoveTimeout, readOnly: false,
            runsRepositoryHooks: true
        )
        guard result.succeeded else { throw Self.failure(result) { .worktreeRemoveFailed(output: $0) } }
        logger.notice("worktree removed")
    }
}

extension CLIGitWorktreeService {
    /// The listed worktree `folder` is: matched by path first (this also finds a bare main entry), else by the
    /// folder's top level. - Throws: `.worktreeNotFound` when neither matches, or the folder is gone (prunable).
    func record(for folder: URL, in worktrees: [GitWorktree]) async throws(GitError) -> GitWorktree {
        var match = worktrees.first { WorktreeFolders.same($0.path, folder) }
        if match == nil {
            let toplevel = try await queries.toplevel(in: folder)
            match = worktrees.first { WorktreeFolders.same($0.path, toplevel) }
        }
        guard let match, !match.isPrunable else { throw .worktreeNotFound }
        return match
    }

    /// The recorded `kiteBase` when that branch still exists, else the main worktree's branch; `nil` for the main
    /// worktree without a record and when the fallback is the worktree's own branch or missing (detached, bare).
    func base(of record: GitWorktree, main: GitWorktree, in folder: URL) async throws(GitError) -> String? {
        if let branch = record.branch, let recorded = try await queries.recordedBase(of: branch, in: folder),
           recorded != branch, try await refs.branchExists(recorded, in: folder)
        {
            return recorded
        }
        guard !record.isMain, let fallback = main.branch, fallback != record.branch else { return nil }
        return fallback
    }

    /// Main: reported as such, nothing inspected. Otherwise the worktree's changes (tracked and untracked, not ignored)
    /// and the commits of its HEAD that the base does not have.
    func check(_ record: GitWorktree, main: GitWorktree) async throws(GitError) -> GitWorktreeRemovalCheck {
        guard !record.isMain else {
            return GitWorktreeRemovalCheck(worktree: record, changedFiles: [], base: nil, unmergedCommitCount: 0)
        }
        let filterOverrides = try await RepositoryFilterGuard(commands: commands).environment(for: record.path)
        let result = try await commands.run(
            Self.statusSubcommand, arguments: Self.statusArguments, in: record.path,
            timeout: GitKitTiming.statusTimeout, extraEnvironment: filterOverrides
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        let changed = try GitStatusParser().parse(result.standardOutput).changes
            .filter { $0.kind != .ignored }
            .map(\.repositoryPath)
        let base = try await base(of: record, main: main, in: record.path)
        var unmerged = 0
        if let base, let head = record.head {
            unmerged = try await queries.unmergedCount(base: base, head: head, in: record.path)
        }
        return GitWorktreeRemovalCheck(
            worktree: record,
            changedFiles: changed,
            base: base,
            unmergedCommitCount: unmerged
        )
    }
}
