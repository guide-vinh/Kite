import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), step 50 W4: the whole Settings → General pane with the notification rows (end
/// of the AI agents group since step 50 X3c; before, Settings → Shell's Behavior group) in their three states (off; on
/// and allowed; on and denied, with the hint and the System Settings button) at Small and Extra Large, English and
/// Vietnamese, light and dark, as `s50-notify-<state>-<size>-<locale>-<light|dark>.png`.
@MainActor
struct TerminalNotificationSettingsSnapshotTests {
    private static let paneHeight: CGFloat = 1250

    enum State: String, CaseIterable, Sendable {
        case off, on, denied
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: State.allCases, [UITextSize.small, .extraLarge])
    func shellPane(state: State, size: UITextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for language in ["en", "vi"] {
            for (appearanceName, appearance) in SnapshotRenderer.appearances {
                let store = FakeSettingsStore()
                store.set(state != .off, for: AppSettings.terminalNotifiesInBackground)
                let poster = FakeLocalNotificationPoster(status: state == .denied ? .denied : .authorized)
                let notifications = TerminalNotificationSettingsViewModel(
                    store: store, poster: poster, opener: FakeExternalURLOpener()
                )
                await notifications.refreshPermission()
                let settings = TextSizeSnapshotTests.theme(size, store: store)
                let view = GeneralSettingsView(viewModel: GeneralSettingsViewModel(store: store))
                    .padding(Layout.panelGutter)
                    .background { ShellGlassBackground() }
                    .appTheme(settings)
                    .environment(TerminalEngineSettingsViewModel(store: store))
                    .environment(TerminalBehaviorSettingsViewModel(store: store))
                    .environment(notifications)
                    .environment(\.locale, Locale(identifier: language))
                let width = size.scale.length(Layout.settingsWindowWidth)
                let window = SnapshotRenderer.window(
                    with: view, appearance: appearance, size: NSSize(width: width, height: Self.paneHeight)
                )
                let name = "s50-notify-\(state.rawValue)-\(size.rawValue)-\(language)"
                try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
                window.close()
            }
        }
    }
}
