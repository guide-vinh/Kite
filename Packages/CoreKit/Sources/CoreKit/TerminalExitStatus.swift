/// How a terminal session's shell process ended.
public enum TerminalExitStatus: Sendable, Equatable {
    /// The shell exited normally with this exit code.
    case exited(Int32)
    /// The shell was terminated by this uncaught signal.
    case signaled(Int32)
    /// The terminal backend reported no usable status (e.g. an I/O error).
    case unknown
}
