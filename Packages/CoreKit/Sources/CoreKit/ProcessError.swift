import Foundation

/// Failures of `ProcessRunner.run`. A process that ran and exited non-zero is not an error
/// (see `ProcessResult.status`).
public enum ProcessError: Error, LocalizedError, Sendable, Equatable {
    /// `Process.run()` threw; `reason` is the underlying error's localized description.
    case launchFailed(executable: URL, reason: String)
    /// The process did not finish within `timeout` and was terminated.
    case timedOut(executable: URL, timeout: Duration)
    /// The calling task was cancelled and the process was terminated.
    case cancelled(executable: URL)

    public var errorDescription: String? {
        switch self {
        case let .launchFailed(executable, reason):
            let name = executable.lastPathComponent
            return String(localized: "Could not start “\(name)”: \(reason)", bundle: .module)
        case let .timedOut(executable, timeout):
            let name = executable.lastPathComponent
            let limit = timeout.formatted(.units(width: .wide))
            return String(localized: "“\(name)” did not finish within \(limit) and was stopped.", bundle: .module)
        case let .cancelled(executable):
            let name = executable.lastPathComponent
            return String(localized: "“\(name)” was cancelled and stopped.", bundle: .module)
        }
    }
}
