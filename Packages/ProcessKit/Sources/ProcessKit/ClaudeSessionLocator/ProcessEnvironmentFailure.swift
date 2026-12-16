/// Why a process's environment (CHATVIEW) or arguments (RCRESUME) were not read, for the log by name only.
enum ProcessEnvironmentFailure: String, Sendable, Equatable {
    /// The process is gone (or its pid now belongs to a process started at another time).
    case noSuchProcess
    /// The process belongs to another user: never read.
    case otherUser
    /// `sysctl` refused or failed (its errno is logged).
    case sysctlFailed
    /// The system's argument size is unusable (zero or above `ProcessKitLimits.processArgumentsMaxBytes`).
    case bufferSize
}
