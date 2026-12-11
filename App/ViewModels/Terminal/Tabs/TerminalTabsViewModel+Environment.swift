import CoreKit
import Foundation

/// Waiting for the login-shell environment (`activate()`) and the notice when it is the app's own one.
extension TerminalTabsViewModel {
    /// The resolved environment, or `nil` while it is still loading.
    var environment: ShellEnvironment? {
        host.readyEnvironment
    }

    /// Shown when the environment is the app's own one because the login shell could not be captured.
    var showsFallbackNotice: Bool {
        guard case .fallback = environment?.source else {
            return false
        }
        return !isFallbackNoticeDismissed
    }

    /// Returns the environment once the loader is ready, or `nil` if the calling task was cancelled first
    /// (`KiteTerminalHost.shellEnvironment()`, which every tab's surface shares).
    func waitForEnvironment() async -> ShellEnvironment? {
        await host.shellEnvironment()
    }
}
