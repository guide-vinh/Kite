import Foundation

/// The sessions board (G3): one view model app-wide over the registry (the menu bar's source), its rows opened and
/// reviewed through `TerminalNotificationRouter`, detection by the rail's one poller. The environment owns it; no
/// singleton. Its visibility also makes the agent tabs' facts wanted (`menuBarSessions`, `boardIsVisible`).
extension AppEnvironment {
    static func sessionsBoard(
        registry: WorkspaceRegistry, windows: ProjectWindowsModel, switcher: AppKitProjectWindowSwitcher,
        rail: ProjectRailViewModel, timer: FocusJumpTimer
    ) -> SessionsBoardViewModel {
        let router = TerminalNotificationRouter(
            windows: windows, workspaces: registry, bringForward: { switcher.bringForward(window: $0) }, timer: timer
        )
        let routing = SessionsBoardRouting(
            open: { router.open($0) },
            review: { router.review($0) },
            reviewUnavailableReason: { router.reviewUnavailableReason($0) },
            selectedTab: { selectedTerminalTab(windows: windows, registry: registry) }
        )
        return SessionsBoardViewModel(source: registry, routing: routing, startDetection: { rail.startPolling() })
    }

    /// The acting terminal tab (`TerminalTabsViewModel.actingTabID`: the one focused last, in the panel or the editor
    /// area) of the front project window's active project (`ProjectWindowsModel.frontProject`).
    static func selectedTerminalTab(
        windows: ProjectWindowsModel, registry: WorkspaceRegistry
    ) -> TerminalNotificationTarget? {
        guard let project = windows.frontProject,
              let tab = registry.existingWorkspace(for: project)?.terminal.actingTabID
        else {
            return nil
        }
        return TerminalNotificationTarget(project: project, tab: tab)
    }
}
