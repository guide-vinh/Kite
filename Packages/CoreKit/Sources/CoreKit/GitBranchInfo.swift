/// Branch headers reported by `git status --branch`.
public struct GitBranchInfo: Sendable, Equatable {
    public var head: GitHead
    /// The upstream branch name, e.g. `origin/main`, or `nil` when none is configured.
    public var upstream: String?
    /// Commits ahead/behind the upstream; `nil` when there is no upstream or it is gone.
    public var aheadBehind: GitAheadBehind?

    public init(head: GitHead, upstream: String?, aheadBehind: GitAheadBehind?) {
        self.head = head
        self.upstream = upstream
        self.aheadBehind = aheadBehind
    }
}
