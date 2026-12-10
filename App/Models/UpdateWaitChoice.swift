import Foundation

/// The answer to "N terminals are still running commands" before an update relaunch (UPDATEWAIT,
/// `UpdateRelaunchGuard`).
enum UpdateWaitChoice: Sendable, Equatable {
    /// The default: the update installs and Kite relaunches on its own once no terminal runs a command.
    case whenTheyFinish
    /// Install and relaunch now; the commands stop.
    case now
    /// Not now: the relaunch stays held, and the update installs when Kite quits (Sparkle's install on quit).
    case later
}
