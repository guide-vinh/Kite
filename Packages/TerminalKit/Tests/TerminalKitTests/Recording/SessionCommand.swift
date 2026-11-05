import Foundation

/// Runs one program from the system default path to completion on its own PTY (setup commands, `--version`), with
/// a recording's clean environment, and returns its output and raw `waitpid` status.
enum SessionCommand {
    static func run(
        _ executableName: String,
        _ arguments: [String],
        in environment: SessionEnvironment
    ) async throws -> (output: [UInt8], status: Int32) {
        guard let executable = SystemPath.executable(named: executableName) else {
            throw SessionRecorderError.programNotFound(executableName)
        }
        let session = try RecordingPTYSession(
            environment.request(executable, arguments: arguments),
            size: RecordingLimits.defaultSize
        )
        do {
            let status = try await session.waitForExit()
            await session.terminate()
            return (session.output, status)
        } catch {
            await session.terminate()
            throw error
        }
    }

    /// The first non-empty line of `executableName versionArguments`, without line-break characters.
    static func versionLine(
        _ executableName: String,
        _ arguments: [String],
        in environment: SessionEnvironment
    ) async throws -> String {
        let output = try await run(executableName, arguments, in: environment).output
        let text = String(decoding: output, as: UTF8.self)
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        return lines.first { !$0.isEmpty } ?? ""
    }
}
