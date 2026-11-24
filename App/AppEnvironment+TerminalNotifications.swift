import AppKit
import CoreKit
import os
import TerminalKit
import TerminalUI

/// Background terminal notifications (step 50 W4): one centre for every project's terminal panel, the Settings view
/// model over the same poster, and the click's route. Under tests the poster and the Dock badge are inert: no
/// permission question, no notification, no badge.
extension AppEnvironment {
    static func terminalNotifications(
        isUnderTest: Bool, store: any SettingsStore, logger: Logger
    ) -> (center: TerminalAttentionCenter, settings: TerminalNotificationSettingsViewModel) {
        let poster: any LocalNotificationPosting = isUnderTest
            ? InertLocalNotificationPoster() : UserNotificationCenterPoster()
        let badge: any DockBadgeShowing = isUnderTest ? InertDockBadge() : AppKitDockBadge()
        let opener: any ExternalURLOpening = isUnderTest ? InertExternalURLOpener() : WorkspaceExternalURLOpener()
        let center = TerminalAttentionCenter(poster: poster, badge: badge, store: store, logger: logger)
        let settings = TerminalNotificationSettingsViewModel(store: store, poster: poster, opener: opener)
        return (center, settings)
    }

    /// The owner of secure input at password prompts (FR-TERM-88); under tests it never calls the system.
    /// Each panel's `KiteTerminalHost` gives the Settings switch as the policy of its requests.
    static func terminalSecureInput(isUnderTest: Bool, logger: Logger) -> TerminalSecureInputCoordinator {
        let controller: any SecureEventInputControlling = isUnderTest
            ? InertSecureEventInput() : SystemSecureEventInput(logger: logger)
        return TerminalSecureInputCoordinator(controller: controller)
    }

    /// A click on a notification brings its project's window, the project and the tab forward.
    static func routeTerminalNotifications(
        of center: TerminalAttentionCenter, windows: ProjectWindowsModel, registry: WorkspaceRegistry,
        switcher: AppKitProjectWindowSwitcher
    ) {
        let router = TerminalNotificationRouter(windows: windows, workspaces: registry) {
            switcher.bringForward(window: $0)
        }
        center.onOpen = { router.open($0) }
    }

    /// `terminal`, reporting to `center` and asking `secureInput` at password prompts (FR-TERM-88).
    static func connected(
        _ terminal: TerminalTabsViewModel,
        to center: TerminalAttentionCenter,
        secureInput: TerminalSecureInputCoordinator
    ) -> TerminalTabsViewModel {
        terminal.connectAttention(center)
        terminal.connectSecureInput(secureInput)
        return terminal
    }
}
