/// Which side of a file's changes a diff shows.
public enum GitDiffSource: Sendable, Equatable {
    /// Worktree against the index.
    case unstaged
    /// Index against HEAD.
    case staged
    /// A file that is not tracked: its whole content as additions.
    case untracked
    /// One snapshot tree against another (session changes, see `GitSnapshotting`).
    case trees(old: GitTreeID, new: GitTreeID)
}
