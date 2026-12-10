import CoreKit

/// The session's changed files for a handoff file (G9): what G2's baseline says changed since the agent started.
enum HubHandoffChanges: Sendable, Equatable {
    /// The tab has no session baseline in a repository (G2): the file has no changed-files section.
    case notTracked
    /// The list is being read; the sheet's Send waits for it.
    case loading
    /// What changed, in git's order (may be empty).
    case listed([GitSessionChange])
    /// Git could not read the list (the error is in the banner); the file says so.
    case unreadable

    var isLoading: Bool {
        self == .loading
    }
}
