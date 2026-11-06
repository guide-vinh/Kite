/// The outcome of `GitDiffProviding.diff(_:in:)`.
public enum GitDiffResult: Sendable, Equatable {
    case diff(GitFileDiff)
    case noChanges
    /// The diff is over GitKit's size limits (bytes or lines) and is not shown.
    case tooLarge
    /// Git produced a combined diff (`diff --cc`) for a conflicted path.
    case unmerged
}
