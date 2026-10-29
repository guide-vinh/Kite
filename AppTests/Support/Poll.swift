import Foundation

/// Polls a main-actor condition until it holds or a deadline passes.
enum Poll {
    /// Interval between two checks.
    static let interval: Duration = .milliseconds(5)
    /// Default deadline for conditions that should hold almost at once (fakes, no real I/O).
    static let defaultTimeout: Duration = .seconds(5)

    /// Returns `true` as soon as `condition` holds, `false` if it still does not after `timeout`.
    @MainActor
    static func until(
        timeout: Duration = defaultTimeout,
        _ condition: @MainActor () async -> Bool
    ) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while clock.now < deadline {
            if await condition() {
                return true
            }
            do {
                try await Task.sleep(for: interval)
            } catch {
                return await condition() // Cancelled: answer with the current state.
            }
        }
        return await condition()
    }
}
