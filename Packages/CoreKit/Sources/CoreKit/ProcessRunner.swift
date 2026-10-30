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

    /// Like `run(executable:arguments:environment:currentDirectory:standardInput:timeout:)`, but never holds more than
    /// `outputLimit` bytes of stdout (`nil`: no limit). When stdout reaches the limit, reading stops, the process is
    /// terminated (like a timeout: SIGTERM, then SIGKILL after the grace period) and the result is returned with its
    /// first `outputLimit` stdout bytes and `isOutputTruncated == true`. stderr is not limited.
    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        standardInput: Data?,
        timeout: Duration,
        outputLimit: Int?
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

    /// Default for runners that cannot stop reading early (test fakes): runs without a limit and cuts the result to
    /// `outputLimit` afterwards, so callers see the same truncated result shape. Memory is not bounded by this default;
    /// `FoundationProcessRunner` implements the real bound.
    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        standardInput: Data?,
        timeout: Duration,
        outputLimit: Int?
    ) async throws(ProcessError) -> ProcessResult {
        let result = try await run(
            executable: executable,
            arguments: arguments,
            environment: environment,
            currentDirectory: currentDirectory,
            standardInput: standardInput,
            timeout: timeout
        )
        guard let outputLimit, result.standardOutput.count > outputLimit else { return result }
        return ProcessResult(
            status: result.status,
            standardOutput: Data(result.standardOutput.prefix(max(outputLimit, 0))),
            standardError: result.standardError,
            isOutputTruncated: true
        )
    }
}
