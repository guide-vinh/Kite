/// All durations used by FileSystemKit.
public enum FileSystemTiming {
    /// Default trailing debounce for `FileWatcher.events(for:debounce:)`.
    public static let defaultDebounce: Duration = .milliseconds(200)
    /// Latency passed to `FSEventStreamCreate` (how long FSEvents batches before calling back).
    public static let streamLatency: Duration = .milliseconds(50)
    /// Upper bound from the first pending raw event to the emitted event, so continuous writes still
    /// refresh the tree within about one second.
    public static let maxCoalescingDelay: Duration = .milliseconds(800)
    /// Trailing debounce of the directly watched folders (`VnodeFolderWatcher`): gathers one program's burst.
    public static let folderWatchDebounce: Duration = .milliseconds(50)
    /// Upper bound from the first pending change of a directly watched folder to its report.
    public static let folderWatchMaxDelay: Duration = .milliseconds(200)
}
