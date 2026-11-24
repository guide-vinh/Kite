/// A tree object written from the working tree as it was at one moment (tracked changes plus untracked, not ignored
/// files). Nothing references it: taking it changes no ref, index, stash or file of the user.
public struct GitSnapshot: Sendable, Equatable {
    public var tree: GitTreeID
    /// Every untracked, not ignored path left out, with its reason, in git's order.
    public var excluded: [GitSnapshotExclusion]

    public init(tree: GitTreeID, excluded: [GitSnapshotExclusion] = []) {
        self.tree = tree
        self.excluded = excluded
    }
}
