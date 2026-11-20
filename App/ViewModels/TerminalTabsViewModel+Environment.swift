import CoreKit
import Foundation

/// Waiting for the login-shell environment (`activate()`).
extension TerminalTabsViewModel {
    /// Returns the environment once the loader is ready, or `nil` if the calling task was cancelled first.
    func waitForEnvironment() async -> ShellEnvironment? {
        while !Task.isCancelled {
            if let environment {
                return environment
            }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                withObservationTracking {
                    _ = environment
                } onChange: {
                    continuation.resume()
                }
            }
        }
        return nil
    }
}
