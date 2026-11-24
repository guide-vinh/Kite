import CoreKit
import Foundation

/// Waiting for the login-shell environment (`activate()`).
extension TerminalTabsViewModel {
    /// Returns the environment once the loader is ready, or `nil` if the calling task was cancelled first
    /// (`KiteTerminalHost.shellEnvironment()`, which every tab's surface shares).
    func waitForEnvironment() async -> ShellEnvironment? {
        await host.shellEnvironment()
    }
}
