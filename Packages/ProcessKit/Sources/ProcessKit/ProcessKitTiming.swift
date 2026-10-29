/// Named durations used by ProcessKit.
public enum ProcessKitTiming {
    /// Upper bound for `$SHELL -l -i -c ...` (rc files with nvm/conda can be slow; launch must not hang on them).
    public static let loginShellEnvironmentTimeout: Duration = .seconds(10)
    /// Time between SIGTERM and SIGKILL when a process is stopped after a timeout or cancellation.
    public static let terminationGracePeriod: Duration = .seconds(2)
}
