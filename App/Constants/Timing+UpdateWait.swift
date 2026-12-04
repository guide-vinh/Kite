import Foundation

/// Holding an update relaunch while terminal commands run (UPDATEWAIT, `UpdateRelaunchGuard`).
extension Timing {
    /// How often the terminals are probed again after "Update When They Finish", until none runs a command.
    static let updateWaitPollInterval: Duration = .seconds(5)
}
