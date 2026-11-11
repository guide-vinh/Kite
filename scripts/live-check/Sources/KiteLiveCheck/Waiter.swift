import Foundation
import LiveCheckCore

/// Polls a condition until it holds or a timeout from `Timing` passes. The only way the harness waits for something;
/// it never sleeps without a named constant. Throws `CancellationError` when the run is cancelled (SIGINT/SIGTERM).
enum Waiter {
    @MainActor
    static func until(
        timeout: Duration = Timing.defaultWait,
        poll: Duration = Timing.pollInterval,
        _ condition: () async throws -> Bool
    ) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while true {
            if try await condition() {
                return true
            }
            if clock.now >= deadline {
                return false
            }
            try await Task.sleep(for: poll)
        }
    }

    /// A fixed pause, named by the caller's `Timing` constant (e.g. `Timing.settleAfterInput`).
    static func pause(_ duration: Duration) async throws {
        try await Task.sleep(for: duration)
    }
}
