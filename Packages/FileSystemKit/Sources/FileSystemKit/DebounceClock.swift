/// What the watcher's debounce reads the time from and waits on. Production uses `ContinuousDebounceClock`; tests
/// inject a manual clock so they decide when time passes instead of sleeping.
protocol DebounceClock: Sendable {
    var now: ContinuousClock.Instant { get }

    /// Returns at `deadline`. Throws `CancellationError` when the calling task is cancelled first.
    func sleep(until deadline: ContinuousClock.Instant) async throws
}
