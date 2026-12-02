import Foundation

/// What `ClaudeSessionLocator` found for a process (CHATVIEW), before it becomes a `ClaudeSessionLocation`.
enum ClaudeLocatorOutcome: Sendable, Equatable {
    case found(ClaudeLocatedRecord)
    /// The candidate folders looked in, in order, each once.
    case notFound(foldersSearched: [URL])
}
