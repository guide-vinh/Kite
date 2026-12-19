#if DEBUG
    import Foundation
    import os

    extension AppEnvironment {
        /// The live-check hook (LIVEFREE), started only in the harness's renamed copy launched with its argument
        /// (`LiveCheckHookPolicy`); Debug builds only.
        static func liveCheckHook(
            bundle: Bundle, keymap: KeymapSettingsViewModel, registry: WorkspaceRegistry,
            dashboard: HubDashboardViewModel,
            rail: ProjectRailViewModel, board: SessionsBoardViewModel, updates: UpdatesViewModel, logger: Logger
        ) -> LiveCheckHook? {
            var keyActions = LiveCheckKeyActions(
                keymap: { keymap.keymap }, workspaces: { registry.openWorkspaces },
                toggleDashboard: { [weak dashboard] project in
                    guard let dashboard, dashboard.isHub(project) else {
                        return false
                    }
                    dashboard.toggle(in: project)
                    return true
                }
            )
            keyActions.cycleProject = { [weak rail] direction, project in
                rail?.goToAdjacentProject(direction, from: project) ?? false
            }
            keyActions.boardRows = { [weak board] in board?.rows ?? [] }
            return LiveCheckHook.installIfRequested(
                bundle: bundle, arguments: ProcessInfo.processInfo.arguments, keyActions: keyActions,
                updateRelaunch: LiveCheckUpdateRelaunch(updates: updates), logger: logger
            )
        }
    }
#endif
