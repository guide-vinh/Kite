/// Lifecycle of a `KiteTerminalSession`. Transitions only move forward.
enum KiteTerminalSessionState: Equatable {
    case idle
    /// `start()` validated the configuration; the PTY spawn runs in the background.
    case starting
    case running
    /// `terminate()` was called on a running shell; the PTY layer reports the status.
    case terminating
    case exited
}
