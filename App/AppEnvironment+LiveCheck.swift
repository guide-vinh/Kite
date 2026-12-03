#if DEBUG
import Foundation
import os

extension AppEnvironment {
    /// The live-check hook (LIVEFREE), started only in the harness's renamed copy launched with its argument
    /// (`LiveCheckHookPolicy`); Debug builds only.
    static func liveCheckHook(
        bundle: Bundle, keymap: KeymapSettingsViewModel, registry: WorkspaceRegistry, dashboard: HubDashboardViewModel,
        logger: Logger
    ) -> LiveCheckHook? {
        let keyActions = LiveCheckKeyActions(
            keymap: { keymap.keymap }, workspaces: { registry.openWorkspaces },
            toggleDashboard: { [weak dashboard] project in
                guard let dashboard, dashboard.isHub(project) else {
                    return false
                }
                dashboard.toggle(in: project)
                return true
            }
        )
        return LiveCheckHook.installIfRequested(
            bundle: bundle, arguments: ProcessInfo.processInfo.arguments, keyActions: keyActions, logger: logger
        )
    }
}
#endif
