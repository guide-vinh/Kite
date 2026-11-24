/// A tree object written from the working tree as it was at one moment (tracked changes plus untracked, not ignored
/// files). Nothing references it: taking it changes no ref, index, stash or file of the user.
public struct GitSnapshot: Sendable, Equatable {
    public var tree: GitTreeID
    /// Untracked files left out because each is larger than the per-file snapshot limit, in git's order.
    public var skippedLargeFiles: [GitRepositoryPath]

    public init(tree: GitTreeID, skippedLargeFiles: [GitRepositoryPath] = []) {
        self.tree = tree
        self.skippedLargeFiles = skippedLargeFiles
    }
}
