/// Bounded polling for asynchronous conditions in tests.
enum Polling {
    /// Returns `true` as soon as `condition` holds, `false` after `timeout`. Never waits unbounded.
    static func waitUntil(
        timeout: Duration = TestTiming.eventTimeout,
        _ condition: @Sendable () async -> Bool
    ) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while clock.now < deadline {
            if await condition() {
                return true
            }
            do {
                try await Task.sleep(for: TestTiming.pollInterval)
            } catch {
                return false
            }
        }
        return await condition()
    }
}
