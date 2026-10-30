import Foundation

/// The outcome of a process that ran to completion (normal exit or uncaught signal).
public struct ProcessResult: Sendable, Equatable {
    public let status: ProcessExitStatus
    public let standardOutput: Data
    public let standardError: Data
    /// stdout reached the run's `outputLimit`: `standardOutput` holds only its first `outputLimit` bytes (it may end in
    /// the middle of a record), and the process was terminated, so `status` is usually a signal.
    public let isOutputTruncated: Bool

    /// `true` only for a normal exit with code 0.
    public var succeeded: Bool {
        status == .exited(0)
    }

    public init(
        status: ProcessExitStatus,
        standardOutput: Data,
        standardError: Data,
        isOutputTruncated: Bool = false
    ) {
        self.status = status
        self.standardOutput = standardOutput
        self.standardError = standardError
        self.isOutputTruncated = isOutputTruncated
    }
}
