import CoreKit
import Foundation
import os

/// The composition root's worktrees (G5): one `CLIGitWorktreeService` per use from the workspaces' git wiring (the
/// same runner and resolved environment, `WorkspaceServices.makeGitServices`), the open projects' facts, New AI Session
/// in New Worktree… and Remove Worktree…. The registry's one `onWorkspaceCreated` closure (the coordinator's) is
/// wrapped so it also reaches the worktree launcher and the facts.
extension AppEnvironment {
    struct WorktreeWiring {
        var loader: ShellEnvironmentLoader
        var services: WorkspaceServices
        var picker: ProjectPickerViewModel
        var registry: WorkspaceRegistry
        var windows: ProjectWindowsModel
        var router: ProjectWindowRouter
        var windowCoordinator: ProjectWindowCoordinator
        var logger: Logger
    }

    static func worktreeActions(_ wiring: WorktreeWiring) -> WorktreeActions {
        let service = worktreeService(loader: wiring.loader, services: wiring.services)
        let trust = repositoryTrustGate(loader: wiring.loader, services: wiring.services)
        let facts = ProjectWorktreeFacts(service: service, logger: wiring.logger)
        let launcher = worktreeLauncher(wiring, service: service, trust: trust, facts: facts)
        let removal = worktreeRemoval(wiring, service: service, trust: trust, facts: facts)
        let registry = wiring.registry
        let previous = registry.onWorkspaceCreated
        registry.onWorkspaceCreated = { [weak launcher, weak facts] url in
            previous?(url)
            launcher?.workspaceCreated(url)
            Task { await facts?.refresh(url) }
        }
        return WorktreeActions(facts: facts, launcher: launcher, removal: removal) { [weak registry] in
            registry?.existingWorkspace(for: $0)?.errors
        }
    }

    /// The worktree service once the login-shell environment is ready (the loader is single-flight).
    private static func worktreeService(
        loader: ShellEnvironmentLoader, services: WorkspaceServices
    ) -> @MainActor () async -> (any GitWorktreeManaging)? {
        {
            await loader.load()
            guard case let .ready(environment) = loader.state else {
                return nil // `load()` returns only once the state is `.ready`.
            }
            return services.makeGitServices(environment).worktrees
        }
    }

    /// The trust step (GITTRUST) of the same git wiring, once the login-shell environment is ready.
    private static func repositoryTrustGate(
        loader: ShellEnvironmentLoader, services: WorkspaceServices
    ) -> @MainActor () async -> RepositoryTrustGate? {
        {
            await loader.load()
            guard case let .ready(environment) = loader.state else {
                return nil // `load()` returns only once the state is `.ready`.
            }
            return services.makeGitServices(environment).trust
        }
    }

    private static func worktreeLauncher(
        _ wiring: WorktreeWiring,
        service: @escaping @MainActor () async -> (any GitWorktreeManaging)?,
        trust: @escaping @MainActor () async -> RepositoryTrustGate?,
        facts: ProjectWorktreeFacts
    ) -> WorktreeSessionLauncher {
        let (registry, router) = (wiring.registry, wiring.router)
        return WorktreeSessionLauncher(.init(
            service: service,
            opener: wiring.picker,
            placeFromSystem: { [weak router] in router?.placeFromSystem($0) },
            startSession: { [weak registry] url in
                guard let terminal = registry?.existingWorkspace(for: url)?.terminal else {
                    return false
                }
                Task {
                    _ = await terminal.waitForEnvironment() // A new workspace: its tab opens once the shell is ready.
                    await terminal.startAISession()
                }
                return true
            },
            showNotice: { [weak registry] url, notice in registry?.existingWorkspace(for: url)?.errors.report(notice) },
            worktreesChanged: { [weak facts] urls in Task { await facts?.refresh(urls) } },
            logger: wiring.logger,
            trust: trust
        ))
    }

    private static func worktreeRemoval(
        _ wiring: WorktreeWiring,
        service: @escaping @MainActor () async -> (any GitWorktreeManaging)?,
        trust: @escaping @MainActor () async -> RepositoryTrustGate?,
        facts: ProjectWorktreeFacts
    ) -> WorktreeRemovalViewModel {
        let (registry, picker) = (wiring.registry, wiring.picker)
        let closer = worktreeProjectCloser(wiring)
        return WorktreeRemovalViewModel(.init(
            service: service,
            closeProject: { [weak registry] folder in
                for url in openProjects(at: folder, in: registry) {
                    let outcome = await closer.close(url)
                    guard outcome == .closed else {
                        return outcome // Cancelled, or a window never answered: nothing is removed.
                    }
                }
                return .closed
            },
            report: { [weak registry, weak picker] error, main in
                if let main, let url = openProjects(at: main, in: registry, exactly: true).first {
                    registry?.existingWorkspace(for: url)?.errors.report(error)
                } else {
                    picker?.report(.worktree(error))
                }
            },
            forgetRecent: { [weak picker] folder in
                let key = ProjectWorktreeFact.comparablePath(folder)
                for url in picker?.recentURLs ?? [] where ProjectWorktreeFact.comparablePath(url) == key {
                    picker?.removeRecent(url)
                }
            },
            worktreesChanged: { [weak registry, weak facts] removed, main in
                facts?.forget(removed)
                let open = main.map { openProjects(at: $0, in: registry) } ?? []
                Task { await facts?.refresh(open) }
            },
            logger: wiring.logger,
            trust: trust
        ))
    }

    private static func worktreeProjectCloser(_ wiring: WorktreeWiring) -> WorktreeProjectCloser {
        let (registry, windows, coordinator) = (wiring.registry, wiring.windows, wiring.windowCoordinator)
        return WorktreeProjectCloser(
            answer: { [weak registry] in registry?.existingWorkspace(for: $0)?.closeAnswer },
            hasWindow: { [weak windows] in windows?.window(containing: $0) != nil },
            requestClose: { [weak coordinator] in coordinator?.requestClose($0) },
            closeWorkspace: { [weak registry] in registry?.close($0) }
        )
    }

    /// The open projects at `folder` or inside it (only at it with `exactly`), paths compared with links resolved.
    @MainActor
    private static func openProjects(at folder: URL, in registry: WorkspaceRegistry?, exactly: Bool = false) -> [URL] {
        let root = ProjectWorktreeFact.comparablePath(folder)
        return (registry?.openProjectURLs ?? []).filter { url in
            let path = ProjectWorktreeFact.comparablePath(url)
            return path == root || (!exactly && path.hasPrefix(root + "/"))
        }
    }
}
