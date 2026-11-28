import CoreKit
import Foundation
import Observation

/// Settings → Shell, Notifications group (step 50 W4): the background notification switch and the long-command
/// threshold, both written to the store at once and read at each trigger. Turning the switch on asks macOS for
/// permission when it never asked (never at launch); when macOS says no, the row shows a hint and a button to System
/// Settings, and the switch stays on but inert. `refreshPermission()` reads the answer again (the pane appears, Kite
/// becomes active after the user changed it in System Settings).
@MainActor
@Observable
final class TerminalNotificationSettingsViewModel {
    /// System Settings → Notifications.
    static let notificationSettingsURL =
        URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")

    var notifiesInBackground: Bool {
        didSet {
            store.set(notifiesInBackground, for: AppSettings.terminalNotifiesInBackground)
            if notifiesInBackground, !oldValue {
                permissionRequest = Task { await requestPermission() }
            }
        }
    }

    var longCommandSeconds: Int {
        didSet { store.set(longCommandSeconds, for: AppSettings.terminalLongCommandSeconds) }
    }

    private(set) var permission: LocalNotificationAuthorization = .notDetermined
    /// Why macOS could not be asked; shown in the switch's hint (in the pane's `\.locale`'s language) until the next
    /// attempt.
    private(set) var permissionError: LocalNotificationError?
    /// The last permission request (tests await it).
    @ObservationIgnored private(set) var permissionRequest: Task<Void, Never>?

    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let poster: any LocalNotificationPosting
    @ObservationIgnored private let opener: any ExternalURLOpening

    init(store: any SettingsStore, poster: any LocalNotificationPosting, opener: any ExternalURLOpening) {
        self.store = store
        self.poster = poster
        self.opener = opener
        notifiesInBackground = store.value(for: AppSettings.terminalNotifiesInBackground)
        let range = Limits.terminalLongCommandSecondsRange
        longCommandSeconds = min(
            max(store.value(for: AppSettings.terminalLongCommandSeconds), range.lowerBound),
            range.upperBound
        )
    }

    var longCommandRange: ClosedRange<Int> {
        Limits.terminalLongCommandSecondsRange
    }

    /// The switch is on and macOS does not allow notifications: the hint and the System Settings button show.
    var showsDeniedHint: Bool {
        notifiesInBackground && permission == .denied
    }

    func refreshPermission() async {
        permission = await poster.authorizationStatus()
    }

    func openNotificationSettings() {
        guard let url = Self.notificationSettingsURL else {
            return
        }
        opener.open(url)
    }

    private func requestPermission() async {
        permissionError = nil
        do throws(LocalNotificationError) {
            permission = try await poster.requestAuthorization()
        } catch {
            permissionError = error
            permission = await poster.authorizationStatus()
        }
    }
}
