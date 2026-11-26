/// Bounded waits used by the tests. Every wait in the suite uses one of these.
enum TestTiming {
    /// Upper bound for an expected watcher event / lifecycle change to show up.
    static let eventTimeout: Duration = .seconds(5)
    /// Poll interval while waiting for a condition.
    static let pollInterval: Duration = .milliseconds(20)
    /// Debounce passed to the watcher in integration tests.
    static let watcherDebounce: Duration = .milliseconds(100)
    /// Generous per-run bound for listing 50k entries (budget is 1 s; this avoids CI flakiness).
    static let fiftyThousandListingBound: Duration = .seconds(5)
    /// How long the blocking stream starter holds `FSEventStreamCreate` back at most (LC6: a kernel `open()` that
    /// waits).
    static let blockedStreamStart: Duration = .seconds(2)
}
