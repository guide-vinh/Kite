import AppKit
import CoreKit
import os
import SwiftUI

/// The menu bar's AI sessions (steps 51, 52): the view model over the workspaces, the status item controller that
/// shows it, and the agent tabs' facts feed (read only while the icon is shown). Under tests the host is inert (no
/// status item, no panel), as the notification poster is. Nothing here is a singleton: the environment owns the
/// controller, the controller owns the view model and the status item.
extension AppEnvironment {
    struct MenuBarSessionsParts {
        let store: any SettingsStore
        let registry: WorkspaceRegistry
        let windows: ProjectWindowsModel
        let switcher: AppKitProjectWindowSwitcher
        let rail: ProjectRailViewModel
        let appearance: AppearanceSettingsViewModel
        /// Reads the AI tool's own session files (FR-TERM-88).
        let factsReader: any AgentSessionFactsReading
    }

    /// A row goes where a notification click goes (`TerminalNotificationRouter`); Open Kite brings Kite and its
    /// current window forward; detection is the rail's one poller.
    static func menuBarSessions(
        _ parts: MenuBarSessionsParts, appName: String, isUnderTest: Bool, logger: Logger
    ) -> MenuBarStatusItemController {
        let windows = parts.windows
        let switcher = parts.switcher
        let rail = parts.rail
        let router = TerminalNotificationRouter(windows: windows, workspaces: parts.registry) {
            switcher.bringForward(window: $0)
        }
        let viewModel = MenuBarSessionsViewModel(
            source: parts.registry, store: parts.store,
            frontProject: { windows.frontProject },
            openTarget: { router.open($0) },
            openApp: { openKite(windows: windows, switcher: switcher) },
            startDetection: { rail.startPolling() }
        )
        parts.registry.agentFacts = TerminalAgentFactsFeed(reader: parts.factsReader) { [weak viewModel] in
            viewModel?.isShown ?? false
        }
        let host: any MenuBarStatusItemHosting = isUnderTest
            ? InertMenuBarStatusItemHost() : AppKitMenuBarStatusItemHost(logger: logger)
        let appearance = parts.appearance
        return MenuBarStatusItemController(viewModel: viewModel, host: host, appName: appName) { actions in
            AnyView(
                MenuBarSessionsView(viewModel: viewModel, actions: actions, appName: appName)
                    .appTheme(appearance)
            )
        }
    }

    private static func openKite(windows: ProjectWindowsModel, switcher: AppKitProjectWindowSwitcher) {
        NSApp.activate()
        if let window = windows.currentWindow {
            switcher.bringForward(window: window)
        }
    }
}
