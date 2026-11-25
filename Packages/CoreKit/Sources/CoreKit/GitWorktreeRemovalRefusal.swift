/// One reason a worktree is not removed by a plain "Remove Worktree".
public enum GitWorktreeRemovalRefusal: Sendable, Equatable {
    /// The main worktree is never removed.
    case mainWorktree
    /// `git worktree lock`; no override (Kite never unlocks). `reason` as given to `lock --reason`.
    case locked(reason: String?)
    /// Tracked changes or untracked (not ignored) files; removing them needs consent `.discardingChanges`.
    case uncommittedChanges(fileCount: Int)
    /// Commits on the worktree's branch that its base does not have. The branch is kept, so the commits are not lost,
    /// but the user is told before the folder goes.
    case unmergedCommits(count: Int)
}
