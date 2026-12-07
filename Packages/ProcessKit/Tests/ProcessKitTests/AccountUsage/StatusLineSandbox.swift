@testable import ClaudeStatusLine
import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// A temp home, project and records folder, and a stand-in for Claude Code's side of a status line: `sh -c <command>`
/// in the project folder with the JSON on standard input. Never the user's own settings, never the real CLI.
struct StatusLineSandbox {
    static let fiveHourReset = 1_796_700_000.0
    static let weekReset = 1_796_900_000.0

    let root: TemporaryDirectory
    let home: URL
    let project: URL
    let records: URL
    let recorder: URL
    let shell: URL
    let runner: FoundationProcessRunner
    let environment: [String: String]

    init() throws {
        root = try TemporaryDirectory()
        home = try root.makeDirectory("home")
        project = try root.makeDirectory("pro ject's \"app\"")
        records = try root.makeDirectory("re cords")
        recorder = try #require(Self.builtRecorder(), "the package's own recorder, built beside the tests")
        let harness = try #require(ShellScriptHarness())
        shell = harness.shell
        runner = harness.runner()
        environment = harness.childEnvironment.merging(["HOME": home.path, "COLUMNS": "80", "LINES": "24"]) { $1 }
    }

    /// The recorder in the products folder, the first folder above the test bundle's resources that holds it.
    private static func builtRecorder() -> URL? {
        var folder = Bundle.module.bundleURL
        while folder.path != "/" {
            folder.deleteLastPathComponent()
            let candidate = folder.appending(path: "KiteStatusLine")
            if ExecutableFileCheck.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }

    var userSettings: URL {
        home.appending(path: ".claude/settings.json")
    }

    func write(_ command: String?, to file: URL, fields: [String: Any] = [:]) throws {
        var settings: [String: Any] = ["model": "sample", "env": ["SECRET": AgentSessionSandbox.marker]]
        if let command {
            settings["statusLine"] = fields.merging(["type": "command", "command": command]) { $1 }
        }
        try write(
            text: String(bytes: JSONSerialization.data(withJSONObject: settings), encoding: .utf8) ?? "",
            to: file
        )
    }

    func write(text: String, to file: URL) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data(text.utf8).write(to: file)
    }

    func input(fiveHour: Double? = 23.5, week: Double? = 41, project: URL? = nil, padding: Int = 0) throws -> Data {
        var limits: [String: Any] = [:]
        limits["five_hour"] = fiveHour.map { ["used_percentage": $0, "resets_at": Self.fiveHourReset] }
        limits["seven_day"] = week.map { ["used_percentage": $0, "resets_at": Self.weekReset] }
        return try JSONSerialization.data(withJSONObject: [
            "session_id": AgentSessionSandbox.marker, "cwd": (project ?? self.project).path,
            "workspace": ["project_dir": (project ?? self.project).path, "current_dir": "/"],
            "rate_limits": limits, "filler": String(repeating: "x", count: padding),
        ])
    }

    /// Kite's command for the user's `command`, as it stands in the session's settings file.
    func recording(_ command: String?, recorder: URL? = nil, records: URL? = nil) -> String {
        StatusLineCommandText.text(
            recorder: recorder ?? self.recorder, records: records ?? self.records, userCommand: command
        )
    }

    func run(_ command: String, input: Data, environment: [String: String] = [:]) async throws -> ProcessResult {
        try await runner.run(
            executable: shell, arguments: ["-c", command],
            environment: self.environment.merging(environment) { $1 },
            currentDirectory: project, standardInput: input, timeout: .seconds(30)
        )
    }

    func text(_ command: String, input: Data, environment: [String: String] = [:]) async throws -> String {
        let result = try await run(command, input: input, environment: environment)
        return String(bytes: result.standardOutput, encoding: .utf8) ?? ""
    }
}
