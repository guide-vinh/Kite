import CoreKit

/// An updater that never touches the network: records the checks it is asked for and every write of the automatic
/// setting, and lets a test change `canCheckForUpdates` as Sparkle would (`setCanCheck`).
@MainActor
final class FakeUpdateChecker: UpdateChecking {
    private(set) var checkCount = 0
    private(set) var automaticWrites: [Bool] = []
    private(set) var canCheckForUpdates: Bool
    var canCheckForUpdatesDidChange: (@MainActor (Bool) -> Void)?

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

    /// Changes `canCheckForUpdates` and notifies, as Sparkle does when a check starts or ends.
    func setCanCheck(_ value: Bool) {
        canCheckForUpdates = value
        canCheckForUpdatesDidChange?(value)
    }
}
