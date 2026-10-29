/// How an external process ended.
public enum ProcessExitStatus: Sendable, Equatable {
    /// The process exited normally with this exit code.
    case exited(Int32)
    /// The process was terminated by this uncaught signal.
    case signaled(Int32)
}
