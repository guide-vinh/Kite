import CoreKit

/// The trust step's answer for one user-started git action.
enum RepositoryTrustDecision: Sendable, Equatable {
    /// Nothing to ask about, the repository is trusted, or the user chose "Trust and Continue".
    case withRepositoryHooks
    /// "Run Without Repository Hooks" (only offered when the repository's own code is hooks alone).
    case withoutRepositoryHooks
    /// Cancel: nothing runs.
    case cancelled

    /// The service the action runs with: the same one, or its copy that runs no repository hook. `nil` when cancelled.
    func service(_ service: any GitIndexManaging) -> (any GitIndexManaging)? {
        pick(service, hookless: service.withoutRepositoryHooks)
    }

    func service(_ service: any GitCommitting) -> (any GitCommitting)? {
        pick(service, hookless: service.withoutRepositoryHooks)
    }

    func service(_ service: any GitBranchManaging) -> (any GitBranchManaging)? {
        pick(service, hookless: service.withoutRepositoryHooks)
    }

    func service(_ service: any GitWorktreeManaging) -> (any GitWorktreeManaging)? {
        pick(service, hookless: service.withoutRepositoryHooks)
    }

    private func pick<Service>(_ service: Service, hookless: () -> Service) -> Service? {
        switch self {
        case .withRepositoryHooks: service
        case .withoutRepositoryHooks: hookless()
        case .cancelled: nil
        }
    }
}
