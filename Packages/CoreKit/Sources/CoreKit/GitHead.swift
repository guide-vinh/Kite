/// Where HEAD points.
public enum GitHead: Sendable, Equatable {
    /// On a branch with at least one commit.
    case branch(name: String, oid: String)
    /// HEAD points directly at a commit.
    case detached(oid: String)
    /// On a branch that has no commits yet.
    case unborn(name: String)
}
