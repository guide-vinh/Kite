import Foundation

/// The AI session "This session" shows (FR-GIT-23): a terminal tab with a baseline inside the panel's repository.
struct SessionChangesTarget: Sendable, Equatable {
    let tabID: UUID
    let baseline: AISessionBaseline
    /// The Changes panel's repository root: the rows' paths are relative to it.
    let repositoryRoot: URL
}
