public extension GitStatus {
    /// Tracked entries whose index (staged) side differs from HEAD.
    var staged: [GitFileChange] {
        changes.filter { $0.isTrackedChange && $0.indexStatus != .unmodified }
    }

    /// Tracked entries whose worktree side differs from the index.
    var unstaged: [GitFileChange] {
        changes.filter { $0.isTrackedChange && $0.worktreeStatus != .unmodified }
    }

    /// Files git does not track and does not ignore.
    var untracked: [GitFileChange] {
        changes.filter { $0.kind == .untracked }
    }

    /// Entries with unresolved merge conflicts.
    var conflicted: [GitFileChange] {
        changes.filter { $0.kind == .unmerged }
    }
}

private extension GitFileChange {
    /// Ordinary and renamed/copied entries; these are the only ones with staged/unstaged sides.
    var isTrackedChange: Bool {
        kind == .ordinary || kind == .renamedOrCopied
    }
}
