import AppKit
import Foundation

/// The composition root's Search Everywhere wiring: the shared context and the double-⇧ monitor.
extension AppEnvironment {
    /// Search Everywhere's actions come from the app's real main menu, without the hidden alias items and the items
    /// that open Search Everywhere itself.
    static func searchEverywhereContext(
        settingsNavigation: SettingsNavigationViewModel
    ) -> SearchEverywhereContext {
        let actions = MainMenuActionProvider(
            mainMenu: { NSApp.mainMenu },
            servicesMenu: { NSApp.servicesMenu },
            skippedIdentifiers: [CodeFontBiggerAlias.identifier, ChangesToolWindowAlias.identifier],
            skippedTitles: { SearchCommands.searchEverywhereItemTitles() }
        )
        return SearchEverywhereContext(actions: actions, settingsNavigation: settingsNavigation)
    }

    /// Double-⇧ opens Search Everywhere in the key project window (`SearchEverywhereOpener`).
    static func doubleShiftMonitor(workspaces: WorkspaceRegistry) -> DoubleShiftMonitor {
        let opener = SearchEverywhereOpener(
            workspaces: { workspaces.openWorkspaces },
            keyWindow: { NSApp.keyWindow },
            modalWindow: { NSApp.modalWindow }
        )
        return DoubleShiftMonitor(
            installer: AppKitEventMonitorInstaller(),
            detector: DoubleShiftDetector(
                interval: Timing.doubleShiftInterval, now: { ProcessInfo.processInfo.systemUptime }
            ),
            onDoubleShift: { opener.open() }
        )
    }
}
