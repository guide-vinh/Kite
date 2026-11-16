import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 50 W4, Settings → Shell → Notifications: off by default and never asking at launch; turning it on asks
/// macOS once (granted, denied, not determined, a failure); the denied hint and its System Settings button; the
/// threshold stepper's default, range and storage.
@MainActor
struct TerminalNotificationSettingsTests {
    /// The Settings table keys of the notification rows (`SettingsLocalizationTests` checks the whole table).
    nonisolated static let localizationKeys: Set<String> = [
        "settings.shell.notifications.background",
        "settings.shell.notifications.background.note",
        "settings.shell.notifications.denied",
        "settings.shell.notifications.openSystemSettings",
        "settings.shell.notifications.longCommand",
        "settings.shell.notifications.longCommand.value %lld",
        "settings.shell.notifications.longCommand.note",
    ]

    private func viewModel(
        _ poster: FakeLocalNotificationPoster, store: FakeSettingsStore = FakeSettingsStore()
    ) -> (TerminalNotificationSettingsViewModel, FakeExternalURLOpener) {
        let opener = FakeExternalURLOpener()
        return (TerminalNotificationSettingsViewModel(store: store, poster: poster, opener: opener), opener)
    }

    @Test func offByDefaultAndNothingIsAskedAtLaunch() async {
        let poster = FakeLocalNotificationPoster(status: .notDetermined)
        let (settings, _) = viewModel(poster)
        await settings.refreshPermission()
        #expect(!settings.notifiesInBackground)
        #expect(settings.longCommandSeconds == 30)
        #expect(poster.requestCount == 0)
        #expect(!settings.showsDeniedHint)
    }

    @Test func turningItOnAsksOnceAndStoresIt() async {
        let poster = FakeLocalNotificationPoster(status: .notDetermined)
        let store = FakeSettingsStore()
        let (settings, _) = viewModel(poster, store: store)
        settings.notifiesInBackground = true
        await settings.permissionRequest?.value
        #expect(poster.requestCount == 1)
        #expect(settings.permission == .authorized)
        #expect(store.value(for: AppSettings.terminalNotifiesInBackground))
        settings.notifiesInBackground = true // No change: no second question.
        #expect(poster.requestCount == 1)
    }

    @Test func deniedKeepsTheSwitchOnAndShowsTheHintAndButton() async throws {
        let poster = FakeLocalNotificationPoster(status: .notDetermined)
        poster.answer = .denied
        let (settings, opener) = viewModel(poster)
        settings.notifiesInBackground = true
        await settings.permissionRequest?.value
        #expect(settings.notifiesInBackground)
        #expect(settings.showsDeniedHint)
        settings.openNotificationSettings()
        let url = try #require(opener.opened.first)
        #expect(url.scheme == "x-apple.systempreferences")
        settings.notifiesInBackground = false
        #expect(!settings.showsDeniedHint)
    }

    @Test func alreadyDeniedShowsTheHintOnceThePaneReadsIt() async {
        let poster = FakeLocalNotificationPoster(status: .denied)
        let store = FakeSettingsStore()
        store.set(true, for: AppSettings.terminalNotifiesInBackground)
        let (settings, _) = viewModel(poster, store: store)
        await settings.refreshPermission()
        #expect(settings.showsDeniedHint)
    }

    @Test func aFailedQuestionIsShown() async {
        let poster = FakeLocalNotificationPoster(status: .notDetermined)
        poster.requestError = .authorizationFailed
        let (settings, _) = viewModel(poster)
        settings.notifiesInBackground = true
        await settings.permissionRequest?.value
        #expect(settings.permissionError == LocalNotificationError.authorizationFailed.localizedDescription)
        #expect(settings.permission == .notDetermined)
    }

    @Test func theThresholdIsStoredAndClampedWhenRead() {
        let store = FakeSettingsStore()
        store.set(5000, for: AppSettings.terminalLongCommandSeconds)
        let (settings, _) = viewModel(FakeLocalNotificationPoster(), store: store)
        #expect(settings.longCommandSeconds == Limits.terminalLongCommandSecondsRange.upperBound)
        settings.longCommandSeconds = 120
        #expect(store.value(for: AppSettings.terminalLongCommandSeconds) == 120)
    }
}
