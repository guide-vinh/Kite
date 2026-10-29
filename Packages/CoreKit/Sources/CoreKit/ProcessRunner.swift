import Foundation

/// Runs an external process without blocking the calling thread.
public protocol ProcessRunner: Sendable {
    /// Runs `executable` and returns once it has exited.
    ///
    /// - Parameters:
    ///   - environment: passed to the child exactly; not merged with the app's environment.
    ///   - currentDirectory: working directory; `nil` inherits the app's.
    ///   - standardInput: bytes written to the child's stdin, which is then closed. `nil` means stdin is
    ///     the null device (the child reads EOF at once).
    ///   - timeout: after this the process is terminated and `.timedOut` is thrown.
    /// - Throws: `.launchFailed`, `.timedOut`, or `.cancelled` when the calling task is cancelled.
    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        standardInput: Data?,
        timeout: Duration
    ) async throws(ProcessError) -> ProcessResult
}

public extension ProcessRunner {
    /// Runs `executable` with stdin set to the null device (`standardInput: nil`).
    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        timeout: Duration
    ) async throws(ProcessError) -> ProcessResult {
        try await run(
            executable: executable,
            arguments: arguments,
            environment: environment,
            currentDirectory: currentDirectory,
            standardInput: nil,
            timeout: timeout
        )
    }
}
