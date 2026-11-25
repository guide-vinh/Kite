import Foundation

/// What removing one worktree would lose, read just before the confirmation dialog.
public struct GitWorktreeRemovalCheck: Sendable, Equatable {
    public var worktree: GitWorktree
    public var isMain: Bool
    public var isLocked: Bool
    public var lockReason: String?
    /// Tracked changes and untracked files (not ignored), repository-relative to the worktree, in git's order.
    /// Empty for the main worktree (not inspected).
    public var changedFiles: [GitRepositoryPath]
    /// The branch the unmerged commits are counted against; `nil` when no base is known (`baseUnknown`).
    public var base: String?
    /// Commits in the worktree's HEAD that `base` does not have; 0 when `baseUnknown` or HEAD has no commits.
    public var unmergedCommitCount: Int

    public init(
        worktree: GitWorktree,
        changedFiles: [GitRepositoryPath],
        base: String?,
        unmergedCommitCount: Int
    ) {
        self.worktree = worktree
        isMain = worktree.isMain
        isLocked = worktree.isLocked
        lockReason = worktree.lockReason
        self.changedFiles = changedFiles
        self.base = base
        self.unmergedCommitCount = unmergedCommitCount
    }

    /// No base branch was found, so `unmergedCommitCount` could not be counted (it is 0).
    public var baseUnknown: Bool {
        base == nil
    }

    /// Every reason a plain removal (consent `.clean`) is refused, in the order the UI shows them.
    public var refusalReasons: [GitWorktreeRemovalRefusal] {
        var reasons: [GitWorktreeRemovalRefusal] = []
        if isMain {
            reasons.append(.mainWorktree)
        }
        if isLocked {
            reasons.append(.locked(reason: lockReason))
        }
        if !changedFiles.isEmpty {
            reasons.append(.uncommittedChanges(fileCount: changedFiles.count))
        }
        if unmergedCommitCount > 0 {
            reasons.append(.unmergedCommits(count: unmergedCommitCount))
        }
        return reasons
    }

    /// A plain removal goes through: clean, nothing unmerged, not main, not locked.
    public var canRemoveWithoutForce: Bool {
        refusalReasons.isEmpty
    }

    /// Removal can go through after the second confirmation (consent `.keepingUnmergedCommits` or
    /// `.discardingChanges`): not main, not locked.
    public var canRemoveDiscardingChanges: Bool {
        !isMain && !isLocked
    }

    /// The one consent this state of the worktree needs; `nil` for the main or a locked worktree (never removed).
    /// Uncommitted changes need `.discardingChanges`; else commits outside the base need `.keepingUnmergedCommits`.
    public var requiredConsent: GitWorktreeRemovalConsent? {
        guard canRemoveDiscardingChanges else { return nil }
        if !changedFiles.isEmpty {
            return .discardingChanges
        }
        return unmergedCommitCount > 0 ? .keepingUnmergedCommits : .clean
    }
}
