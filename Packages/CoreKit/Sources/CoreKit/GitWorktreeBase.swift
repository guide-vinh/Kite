/// What a linked worktree is compared against (G5-C, "Against <base>"): its base branch, the merge base of that branch
/// and the worktree's HEAD, and that commit's tree (the baseline of the diff).
public struct GitWorktreeBase: Sendable, Equatable, Hashable {
    /// The base branch's short name ("main").
    public let branch: String
    /// `git merge-base <branch> HEAD`.
    public let mergeBase: GitCommitID
    /// The merge base's tree.
    public let tree: GitTreeID

    public init(branch: String, mergeBase: GitCommitID, tree: GitTreeID) {
        self.branch = branch
        self.mergeBase = mergeBase
        self.tree = tree
    }
}
