import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// Builds spawn requests that depend on nothing from the developer's machine: executables are found on the system
/// default PATH (`confstr(_CS_PATH)`), HOME and ENV point into a fresh temp directory, `TERM=xterm-256color`.
struct PTYTestEnvironment {
    /// The interactive shell's prompt; tests wait for it before typing.
    static let prompt = "kite-pty-test$ "
    static let windowSize = PTYWindowSize(rows: 24, columns: 80)

    let directory: URL
    let systemPath: String

    init() async throws {
        directory = try await TerminalTestSupport.makeTemporaryDirectory()
        systemPath = try await TerminalTestSupport.systemDefaultPath()
    }

    /// The executable called `name` in the first system-PATH directory that has it.
    func executable(_ name: String) throws -> URL {
        let candidates = systemPath.split(separator: ":").map {
            URL(filePath: String($0), directoryHint: .isDirectory).appending(path: name)
        }
        let found = candidates.first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
        return try #require(found)
    }

    var environment: [String: String] {
        [
            "PATH": systemPath,
            "HOME": directory.path(percentEncoded: false),
            "ENV": directory.appending(path: "no-env-file").path(percentEncoded: false),
            "TERM": "xterm-256color",
            "PS1": Self.prompt,
        ]
    }

    /// `sh -c script`.
    func shellCommand(_ script: String) async throws -> PTYSpawnRequest {
        let shell = try await TerminalTestSupport.systemShell()
        return request(shell, arguments: ["sh", "-c", script])
    }

    /// An interactive `sh -i` with job control.
    func interactiveShell() async throws -> PTYSpawnRequest {
        let shell = try await TerminalTestSupport.systemShell()
        return request(shell, arguments: ["sh", "-i"])
    }

    func request(_ executable: URL, arguments: [String]) -> PTYSpawnRequest {
        PTYSpawnRequest(
            executable: executable,
            arguments: arguments,
            environment: environment,
            workingDirectory: directory
        )
    }

    func removeDirectory() {
        // Best effort: a leftover temp directory is harmless and must not fail the test that used it.
        try? FileManager.default.removeItem(at: directory)
    }
}
