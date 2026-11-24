import CoreKit
@testable import Kite
import Testing

/// Check for Updates… and Settings > General's automatic switch over a fake updater: the setting (default on,
/// persisted, applied to the updater), the item's enabled state, and the checks it starts.
@MainActor
struct UpdatesViewModelTests {
    private let store = FakeSettingsStore()

    @Test func theSettingIsOnByDefaultUnderItsKey() {
        #expect(AppSettings.checksForUpdatesAutomatically.name == "updates.checksAutomatically")
        #expect(AppSettings.checksForUpdatesAutomatically.defaultValue == true)
        #expect(UpdatesViewModel(store: store, checker: nil).checksAutomatically == true)
    }

    /// Step 49 fix round 1: without an updater the Settings row is disabled (switch, title and hint dimmed by
    /// `SettingsRow`), with one it can be changed. The stored value is kept either way.
    @Test func theSwitchIsDisabledOnlyInABuildWithoutAnUpdater() {
        let without = UpdatesViewModel(store: store, checker: nil)
        #expect(!without.isAvailable)
        #expect(!without.isSwitchEnabled)
        #expect(without.checksAutomatically)
        #expect(UpdatesViewModel(store: store, checker: FakeUpdateChecker()).isSwitchEnabled)
    }

    @Test func theStoredSettingIsAppliedToTheUpdaterAtStart() {
        let fake = FakeUpdateChecker(automaticallyChecksForUpdates: false)
        _ = UpdatesViewModel(store: store, checker: fake)
        #expect(fake.automaticallyChecksForUpdates == true)
        #expect(fake.automaticWrites == [true])

        store.set(false, for: AppSettings.checksForUpdatesAutomatically)
        let off = FakeUpdateChecker(automaticallyChecksForUpdates: true)
        let viewModel = UpdatesViewModel(store: store, checker: off)
        #expect(viewModel.checksAutomatically == false)
        #expect(off.automaticWrites == [false])
    }

    /// Sparkle reschedules on every write, so an equal value is not written again.
    @Test func anEqualValueIsNotWrittenAgain() {
        let fake = FakeUpdateChecker(automaticallyChecksForUpdates: true)
        _ = UpdatesViewModel(store: store, checker: fake)
        #expect(fake.automaticWrites.isEmpty)
    }

    @Test func theSwitchPersistsAndReachesTheUpdater() {
        let fake = FakeUpdateChecker(automaticallyChecksForUpdates: true)
        let viewModel = UpdatesViewModel(store: store, checker: fake)
        viewModel.checksAutomatically = false
        #expect(store.value(for: AppSettings.checksForUpdatesAutomatically) == false)
        #expect(fake.automaticallyChecksForUpdates == false)
        viewModel.checksAutomatically = true
        #expect(store.value(for: AppSettings.checksForUpdatesAutomatically) == true)
        #expect(fake.automaticWrites == [false, true])
        #expect(UpdatesViewModel(store: store, checker: nil).checksAutomatically == true)
    }

    @Test func withoutAnUpdaterTheItemIsDisabledAndTheSwitchStillStores() {
        let viewModel = UpdatesViewModel(store: store, checker: nil)
        #expect(!viewModel.isAvailable)
        #expect(!viewModel.canCheckForUpdates)
        viewModel.checkForUpdates() // Nothing to call; must not crash.
        viewModel.checksAutomatically = false
        #expect(store.value(for: AppSettings.checksForUpdatesAutomatically) == false)
    }

    @Test func checkForUpdatesReachesTheUpdaterOnlyWhileItCanCheck() {
        let fake = FakeUpdateChecker(canCheckForUpdates: true)
        let viewModel = UpdatesViewModel(store: store, checker: fake)
        #expect(viewModel.isAvailable)
        #expect(viewModel.canCheckForUpdates)
        viewModel.checkForUpdates()
        #expect(fake.checkCount == 1)

        fake.setCanCheck(false) // A check is in progress.
        #expect(!viewModel.canCheckForUpdates)
        viewModel.checkForUpdates()
        #expect(fake.checkCount == 1)

        fake.setCanCheck(true)
        #expect(viewModel.canCheckForUpdates)
        viewModel.checkForUpdates()
        #expect(fake.checkCount == 2)
    }

    @Test func anUpdaterThatCannotCheckYetStartsDisabled() {
        let viewModel = UpdatesViewModel(store: store, checker: FakeUpdateChecker(canCheckForUpdates: false))
        #expect(viewModel.isAvailable)
        #expect(!viewModel.canCheckForUpdates)
    }
}
