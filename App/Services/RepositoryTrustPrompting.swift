/// Asks the user about a repository's own code before a git action they started (`RepositoryTrustViewModel`).
@MainActor
protocol RepositoryTrustPrompting: AnyObject, Sendable {
    /// Returns at once when the repository is trusted with exactly this code; otherwise shows the sheet in the
    /// request's window and returns the user's answer.
    func decide(_ request: RepositoryTrustRequest) async -> RepositoryTrustDecision
}
