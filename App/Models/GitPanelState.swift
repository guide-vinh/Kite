/// What the git panel shows.
enum GitPanelState: Sendable, Equatable {
    /// The shell environment (and therefore git) is not resolved yet.
    case waitingForEnvironment
    /// Git is available; the first status is being read.
    case loading
    /// The project folder is not inside a git repository (friendly empty state, no error).
    case notARepository
    /// The first status read failed (the error went to the banner); nothing to show yet.
    case unavailable
    /// The last good status.
    case ready(GitStatusPresentation)
}
