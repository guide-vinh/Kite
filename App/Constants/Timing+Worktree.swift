/// Durations of New AI Session in New Worktree… and Remove Worktree… (G5).
extension Timing {
    /// The longest Remove Worktree… waits for the worktree project's close guard to start after asking its window to
    /// close. The guard starts synchronously when the window exists; only a window record without an AppKit window
    /// reaches this, and the removal then stops with a notice (nothing removed). The user's own answers to the close
    /// questions are not timed.
    static let worktreeCloseGuardStartLimit: Duration = .seconds(2)
}
