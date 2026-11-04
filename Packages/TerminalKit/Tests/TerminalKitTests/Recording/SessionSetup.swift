import Foundation

/// What a script's setup may do in the recording's temp directory: write files, copy a committed fixture file, and
/// run a program from the system default path to completion (with the recording's clean environment).
struct SessionSetup: Sendable {
    let environment: SessionEnvironment

    var directory: URL {
        environment.directory
    }

    /// Writes `text` as UTF-8 to `relativePath` inside the temp directory.
    func write(_ text: String, to relativePath: String) throws {
        try text.write(to: directory.appending(path: relativePath), atomically: true, encoding: .utf8)
    }

    /// Copies the committed file `name` from `Fixtures/sessions/` into the temp directory under the same name.
    func copyFixture(named name: String) throws {
        let source = SessionFixtures.directory.appending(path: name)
        guard FileManager.default.fileExists(atPath: source.path(percentEncoded: false)) else {
            throw SessionRecorderError.missingFixture(name)
        }
        try FileManager.default.copyItem(at: source, to: directory.appending(path: name))
    }

    /// Runs `executableName arguments` on its own PTY in the temp directory and requires exit status 0.
    func run(_ executableName: String, _ arguments: [String]) async throws {
        let status = try await SessionCommand.run(executableName, arguments, in: environment).status
        guard status == 0 else {
            throw SessionRecorderError.setupCommandFailed(executableName, status: status)
        }
    }
}
