import CoreKit
import os

/// The composition root's wiring of the Welcome recents' branch lines (round 3 item 5).
extension AppEnvironment {
    /// The branch lines read through the same `GitService` the workspaces use (`WorkspaceServices.makeGitServices`),
    /// built once the login-shell environment is ready (the loader is single-flight; the first read waits for it).
    static func recentBranches(
        loader: ShellEnvironmentLoader,
        services: WorkspaceServices,
        logger: Logger
    ) -> RecentBranchesViewModel {
        RecentBranchesViewModel(makeService: {
            await loader.load()
            guard case let .ready(environment) = loader.state else {
                return nil // `load()` returns only once the state is `.ready`; no service means no branch lines.
            }
            return services.makeGitServices(environment).status
        }, logger: logger)
    }
}
