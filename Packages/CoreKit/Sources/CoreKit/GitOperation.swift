/// A multi-step git operation that is in progress in a repository.
public enum GitOperation: Sendable, Equatable {
    case none
    /// A merge stopped (e.g. on conflicts); `MERGE_HEAD` exists.
    case merging
    /// A rebase stopped; `rebase-merge` or `rebase-apply` exists.
    case rebasing
}
