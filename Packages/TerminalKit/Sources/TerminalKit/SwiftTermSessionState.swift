import Darwin

/// Lifecycle of a `SwiftTermSession`. Transitions only move forward.
enum SwiftTermSessionState: Equatable {
    case idle
    case running(pid: pid_t)
    /// `terminate()` was called; the reaper will report the status.
    case terminating
    case exited
}
