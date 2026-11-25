import Foundation
import LiveCheckCore

/// Runs one external tool with arguments (never through a shell), its own environment, and a timeout.
struct ShellCommand: Sendable {
    let baseEnvironment: [String: String]

    init(baseEnvironment: [String: String] = ProcessInfo.processInfo.environment) {
        self.baseEnvironment = baseEnvironment
    }

    func run(
        _ tool: URL,
        _ arguments: [String],
        extraEnvironment: [String: String] = [:],
        currentDirectory: URL? = nil,
        timeout: Duration = Timing.toolTimeout
    ) async throws -> ShellResult {
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        process.environment = baseEnvironment.merging(extraEnvironment) { _, new in new }
        if let currentDirectory {
            process.currentDirectoryURL = currentDirectory
        }
        let output = PipeCollector()
        let errors = PipeCollector()
        process.standardOutput = output.pipe
        process.standardError = errors.pipe
        process.standardInput = FileHandle.nullDevice
        let status = try await runToExit(process, timeout: timeout, name: tool.lastPathComponent)
        return await ShellResult(status: status, output: output.text(), errorOutput: errors.text())
    }

    /// Like `run`, but a non-zero exit throws `HarnessError.toolFailed`.
    func checked(
        _ tool: URL,
        _ arguments: [String],
        extraEnvironment: [String: String] = [:],
        currentDirectory: URL? = nil
    ) async throws -> ShellResult {
        let result = try await run(
            tool, arguments, extraEnvironment: extraEnvironment, currentDirectory: currentDirectory
        )
        guard result.succeeded else {
            let shown = ([tool.lastPathComponent] + arguments).joined(separator: " ")
            throw HarnessError.toolFailed(tool: shown, status: result.status, output: result.combined)
        }
        return result
    }

    private func runToExit(_ process: Process, timeout: Duration, name: String) async throws -> Int32 {
        let timedOut = TimeoutFlag()
        let status: Int32 = try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { finished in
                continuation.resume(returning: finished.terminationStatus)
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: error)
                return
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout.timeInterval) {
                if process.isRunning {
                    timedOut.set()
                    process.terminate()
                }
            }
        }
        if timedOut.isSet {
            throw HarnessError.toolTimedOut(name)
        }
        return status
    }
}
