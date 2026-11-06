/// A commit created by `GitCommitting.commit(message:amend:in:)`.
public struct GitCommitResult: Sendable, Equatable {
    /// Full object name of the new HEAD commit.
    public var oid: String

    public init(oid: String) {
        self.oid = oid
    }
}
