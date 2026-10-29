/// The parsed result of `git status` for one repository.
public struct GitStatus: Sendable, Equatable {
    /// Branch information, or `nil` when git reported no branch headers.
    public var branch: GitBranchInfo?
    /// Every changed, untracked, ignored or conflicted entry, in git's output order.
    public var changes: [GitFileChange]

    public init(branch: GitBranchInfo?, changes: [GitFileChange]) {
        self.branch = branch
        self.changes = changes
    }
}
