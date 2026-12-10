import CoreKit

/// One thing the user asked the Changes panel to do. `GitChangesPlan` turns it into git steps against a fresh status.
enum GitChangesOperation: Sendable, Equatable {
    case stage([GitRepositoryPath])
    case unstage([GitRepositoryPath])
    /// An explicit Mark resolved: the only operation that stages a conflicted path.
    case markResolved([GitRepositoryPath])
    /// Git > Stage All.
    case stageAll
    /// Git > Unstage All.
    case unstageAll
    /// The confirmed discard card.
    case discard(tracked: [GitRepositoryPath], untracked: [GitRepositoryPath])
}
