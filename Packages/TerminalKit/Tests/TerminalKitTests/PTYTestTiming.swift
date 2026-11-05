import CoreKit
import os

/// Deadlines for the PTY spawn tests. Every wait is bounded by `processTimeout`, so no test can hang.
enum PTYTestTiming {
    /// Longest wait for any child reaction (output, a process-group change, an exit).
    static let processTimeout: Duration = .seconds(10)
    /// Pause between non-blocking checks; the tests never block a thread in `read` or `waitpid`.
    static let pollInterval: Duration = .milliseconds(10)
    /// How long to keep watching for something that must not happen (a second `onExit`, progress while blocked).
    static let settleInterval: Duration = .milliseconds(300)
    /// A short grace period before SIGKILL, so the "ignores SIGTERM" test stays fast.
    static let shortGracePeriod: Duration = .milliseconds(300)
    /// Upper bound for a call that must not block (a large `write`, `terminate()`) to return.
    static let nonBlockingCallBound: Duration = .milliseconds(200)
    /// Step of the delay before `terminate()` in the terminate-vs-exit race (0, 1, 2, … steps).
    static let raceDelayStep: Duration = .microseconds(100)
    /// Logger for the code under test (category `terminalKit`).
    static let logger = LoggerFactory(subsystem: "TerminalKitTests").logger(for: .terminalKit)
}
