import Foundation

/// Runs an external process without blocking the calling thread.
public protocol ProcessRunner: Sendable {
    /// Runs `executable` and returns once it has exited.
    ///
    /// - Parameters:
    ///   - environment: passed to the child exactly; not merged with the app's environment.
    ///   - currentDirectory: working directory; `nil` inherits the app's.
    ///   - timeout: after this the process is terminated and `.timedOut` is thrown.
    /// - Throws: `.launchFailed`, `.timedOut`, or `.cancelled` when the calling task is cancelled.
    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        timeout: Duration
    ) async throws(ProcessError) -> ProcessResult
}
