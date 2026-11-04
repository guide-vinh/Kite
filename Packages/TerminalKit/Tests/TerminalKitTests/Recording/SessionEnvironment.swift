import Foundation
@testable import TerminalKit

/// The clean environment of one recording, built in one place: a fresh temp directory that is both `HOME` and the
/// working directory, and an environment with nothing from the developer's: `PATH` = system default path, `HOME`,
/// `TERM=xterm-256color`, `LANG=en_US.UTF-8`, plus the script's extras (which cannot override these four).
struct SessionEnvironment: Sendable {
    private static let directoryPrefix = "KiteSessionRecording-"
    private static let terminalType = "xterm-256color"
    private static let locale = "en_US.UTF-8"

    let directory: URL
    let variables: [String: String]

    init(extras: [String: String]) throws {
        guard let systemPath = SystemPath.value else {
            throw SessionRecorderError.systemPathUnavailable
        }
        let directory = FileManager.default.temporaryDirectory
            .appending(path: Self.directoryPrefix + UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let base = [
            "PATH": systemPath,
            "HOME": directory.path(percentEncoded: false),
            "TERM": Self.terminalType,
            "LANG": Self.locale,
        ]
        self.directory = directory
        variables = base.merging(extras) { fixed, _ in fixed }
    }

    /// A request for `executable` with `arguments` (without `argv[0]`, which is the executable's name), run in the
    /// temp directory with this environment.
    func request(_ executable: URL, arguments: [String]) -> PTYSpawnRequest {
        PTYSpawnRequest(
            executable: executable,
            arguments: [executable.lastPathComponent] + arguments,
            environment: variables,
            workingDirectory: directory
        )
    }

    func removeDirectory() {
        // Best effort: a leftover temp directory is harmless and must not hide the recording's own result.
        try? FileManager.default.removeItem(at: directory)
    }
}
