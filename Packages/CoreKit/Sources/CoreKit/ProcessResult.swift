import Foundation

/// The outcome of a process that ran to completion (normal exit or uncaught signal).
public struct ProcessResult: Sendable, Equatable {
    public let status: ProcessExitStatus
    public let standardOutput: Data
    public let standardError: Data

    /// `true` only for a normal exit with code 0.
    public var succeeded: Bool {
        status == .exited(0)
    }

    public init(status: ProcessExitStatus, standardOutput: Data, standardError: Data) {
        self.status = status
        self.standardOutput = standardOutput
        self.standardError = standardError
    }
}
