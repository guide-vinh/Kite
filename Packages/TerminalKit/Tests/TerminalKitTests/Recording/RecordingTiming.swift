/// Every wait of the session recorder is bounded by one of these, so a recording can never hang.
enum RecordingTiming {
    /// Longest wait for a `.waitForOutput` step.
    static let stepTimeout: Duration = .seconds(10)
    /// Longest wait for the child to exit after the last step (also for a setup or `--version` command).
    static let exitTimeout: Duration = .seconds(10)
    /// Longest wait for a SIGKILLed child to be reaped.
    static let reapTimeout: Duration = .seconds(2)
    /// Pause between non-blocking reads; the recorder never blocks a thread in `read` or `waitpid`.
    static let pollInterval: Duration = .milliseconds(10)
    /// Pause a script takes to let a program redraw after a key that has no reliable text to wait for.
    static let settle: Duration = .milliseconds(400)
    /// Short pause between keys that a program must see as separate input (e.g. text, then ESC).
    static let keyGap: Duration = .milliseconds(150)
    /// Longest wait for the login shell that prints its PATH (`LoginShellPath`).
    static let loginShellTimeout: Duration = .seconds(10)
    /// How long the htop script lets htop refresh.
    static let htopRun: Duration = .seconds(2)
}
