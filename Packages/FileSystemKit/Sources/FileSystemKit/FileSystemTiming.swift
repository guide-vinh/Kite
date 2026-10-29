/// All durations used by FileSystemKit.
public enum FileSystemTiming {
    /// Default trailing debounce for `FileWatcher.events(for:debounce:)`.
    public static let defaultDebounce: Duration = .milliseconds(200)
    /// Latency passed to `FSEventStreamCreate` (how long FSEvents batches before calling back).
    public static let streamLatency: Duration = .milliseconds(50)
    /// Upper bound from the first pending raw event to the emitted event, so continuous writes still
    /// refresh the tree within about one second.
    public static let maxCoalescingDelay: Duration = .milliseconds(800)
}
