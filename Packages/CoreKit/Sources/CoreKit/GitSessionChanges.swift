/// What changed since a baseline snapshot: the snapshot of now and the changed paths in git's order.
public struct GitSessionChanges: Sendable, Equatable {
    /// The snapshot taken for "now"; one file's diff is `GitDiffSource.trees(old: baseline, new: current.tree)`.
    public var current: GitSnapshot
    public var changes: [GitSessionChange]

    public init(current: GitSnapshot, changes: [GitSessionChange]) {
        self.current = current
        self.changes = changes
    }
}
