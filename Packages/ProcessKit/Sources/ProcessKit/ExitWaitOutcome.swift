import CoreKit

/// Result of waiting on `ProcessExitMonitor`.
enum ExitWaitOutcome: Sendable, Equatable {
    case exited(ProcessExitStatus)
    case timedOut
    case cancelled
}
