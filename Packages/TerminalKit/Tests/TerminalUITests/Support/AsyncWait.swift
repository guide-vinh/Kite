import Foundation

/// Polls `condition` until it holds or `timeout` passes. Returns whether it held, so tests fail instead of hanging.
@MainActor
func waitUntil(
    timeout: Duration = .seconds(5),
    pollInterval: Duration = .milliseconds(10),
    _ condition: @MainActor () async -> Bool
) async -> Bool {
    let deadline = ContinuousClock.now.advanced(by: timeout)
    while ContinuousClock.now < deadline {
        if await condition() {
            return true
        }
        do {
            try await Task.sleep(for: pollInterval)
        } catch {
            return false // The test task was cancelled.
        }
    }
    return await condition()
}
