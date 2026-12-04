import CoreKit

/// An updater that never touches the network: records the checks it is asked for and every write of the automatic
/// setting, and lets a test change `canCheckForUpdates` as Sparkle would (`setCanCheck`).
@MainActor
final class FakeUpdateChecker: UpdateChecking {
    private(set) var checkCount = 0
    private(set) var automaticWrites: [Bool] = []
    private(set) var canCheckForUpdates: Bool
    var canCheckForUpdatesDidChange: (@MainActor (Bool) -> Void)?
    var willRelaunchForUpdate: (@MainActor () -> Void)?
    var shouldPostponeRelaunch: (@MainActor (_ install: @escaping @MainActor () -> Void) -> Bool)?
    /// How many times the update was installed and the app relaunched (`simulateInstallAndRelaunch`).
    private(set) var relaunchCount = 0

    private var automatic: Bool

    init(canCheckForUpdates: Bool = true, automaticallyChecksForUpdates: Bool = false) {
        self.canCheckForUpdates = canCheckForUpdates
        automatic = automaticallyChecksForUpdates
    }

    var automaticallyChecksForUpdates: Bool {
        get { automatic }
        set {
            automatic = newValue
            automaticWrites.append(newValue)
        }
    }

    func checkForUpdates() {
        checkCount += 1
    }

    /// Announces the relaunch into an installed update, as Sparkle does right before it quits the app.
    func simulateRelaunchForUpdate() {
        willRelaunchForUpdate?()
    }

    /// The user chose Install and Relaunch, as Sparkle runs it: the app may postpone the relaunch
    /// (`shouldPostponeRelaunch`, once); otherwise, or once its install handler runs, the relaunch is announced and
    /// counted. Returns whether the relaunch was postponed.
    @discardableResult
    func simulateInstallAndRelaunch() -> Bool {
        let install: @MainActor () -> Void = { [weak self] in
            self?.relaunchCount += 1
            self?.willRelaunchForUpdate?()
        }
        guard shouldPostponeRelaunch?(install) == true else {
            install()
            return false
        }
        return true
    }

    /// Changes `canCheckForUpdates` and notifies, as Sparkle does when a check starts or ends.
    func setCanCheck(_ value: Bool) {
        canCheckForUpdates = value
        canCheckForUpdatesDidChange?(value)
    }
}
