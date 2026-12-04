import CoreKit
import Observation

/// The app menu's Check for Updates… item and Settings > General's "Check for updates automatically" switch. The
/// switch is Kite's typed setting (`updates.checksAutomatically`, the single source of truth), written to the store and
/// applied to the updater. Without an updater (Debug, tests, a build without a feed or key) the item is disabled, the
/// switch still stores its value and the Settings row says updates are off in this build.
@MainActor
@Observable
final class UpdatesViewModel {
    var checksAutomatically: Bool {
        didSet {
            store.set(checksAutomatically, for: AppSettings.checksForUpdatesAutomatically)
            applySetting()
        }
    }

    /// Whether Check for Updates… is enabled.
    private(set) var canCheckForUpdates: Bool

    /// Whether this build has a running updater.
    var isAvailable: Bool {
        checker != nil
    }

    /// Whether the Settings switch can be changed: only with an updater. Without one the row is disabled (switch,
    /// title and hint dimmed, step 49 fix round 1) and keeps the stored value.
    var isSwitchEnabled: Bool {
        isAvailable
    }

    /// Called right before the updater relaunches Kite into an installed update (AUTORESUME; the composition root
    /// records the AI sessions to start again, `AppEnvironment+UpdateResume`).
    @ObservationIgnored var willRelaunchForUpdate: (@MainActor () -> Void)?
    /// Asked before the updater relaunches Kite into an installed update (UPDATEWAIT; the composition root waits for
    /// running terminal commands, `UpdateRelaunchGuard`): `true` holds the relaunch until `install` runs.
    @ObservationIgnored var shouldPostponeRelaunch: (@MainActor (_ install: @escaping @MainActor () -> Void) -> Bool)?
    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let checker: (any UpdateChecking)?

    init(store: any SettingsStore, checker: (any UpdateChecking)?) {
        self.store = store
        self.checker = checker
        checksAutomatically = store.value(for: AppSettings.checksForUpdatesAutomatically)
        canCheckForUpdates = checker?.canCheckForUpdates ?? false
        applySetting()
        checker?.canCheckForUpdatesDidChange = { [weak self] value in
            self?.canCheckForUpdates = value
        }
        checker?.willRelaunchForUpdate = { [weak self] in
            self?.willRelaunchForUpdate?()
        }
        checker?.shouldPostponeRelaunch = { [weak self] install in
            self?.shouldPostponeRelaunch?(install) ?? false
        }
    }

    /// Check for Updates…: hands the check to the updater (it shows its own progress and result).
    func checkForUpdates() {
        guard canCheckForUpdates, let checker else {
            return
        }
        checker.checkForUpdates()
    }

    /// Writes the setting into the updater only when it differs (Sparkle reschedules on every write).
    private func applySetting() {
        guard let checker, checker.automaticallyChecksForUpdates != checksAutomatically else {
            return
        }
        checker.automaticallyChecksForUpdates = checksAutomatically
    }
}
