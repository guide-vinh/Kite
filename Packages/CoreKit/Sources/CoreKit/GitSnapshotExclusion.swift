/// An untracked, not ignored path a session snapshot left out, and why (FR-GIT-22).
public struct GitSnapshotExclusion: Sendable, Equatable, Hashable {
    public var path: GitRepositoryPath
    public var reason: GitSnapshotExclusionReason

    public init(path: GitRepositoryPath, reason: GitSnapshotExclusionReason) {
        self.path = path
        self.reason = reason
    }
}
