import CoreKit

/// What the "Against <base>" list shows (`BaseChangesViewModel`, G5-C). Every state but `idle` names the base it was
/// read for, so a list read against an older merge base is never shown as the current one's.
enum BaseChangesState: Sendable, Equatable {
    case idle
    case loading(GitWorktreeBase)
    /// The rows in git's order and the snapshot of now they were read against.
    case loaded(GitWorktreeBase, rows: [GitChangeRow], current: GitSnapshot)
    /// The first read for this base failed (a later failure keeps the rows and goes to the banner). The list words
    /// the error in its `\.locale`'s language.
    case failed(GitWorktreeBase, GitError)

    var base: GitWorktreeBase? {
        switch self {
        case .idle: nil
        case let .loading(base), let .loaded(base, _, _), let .failed(base, _): base
        }
    }
}
