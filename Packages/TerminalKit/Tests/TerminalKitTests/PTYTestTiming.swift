/// Deadlines for the PTY spawn tests. Every wait is bounded by `processTimeout`, so no test can hang.
enum PTYTestTiming {
    /// Longest wait for any child reaction (output, a process-group change, an exit).
    static let processTimeout: Duration = .seconds(10)
    /// Pause between non-blocking checks; the tests never block a thread in `read` or `waitpid`.
    static let pollInterval: Duration = .milliseconds(10)
}
