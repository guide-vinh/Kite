import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// A temp folder with a fake Claude Code config folder and a fake Codex home, filled from the test bundle's
/// fixtures (invented data). Never the user's real `~/.claude` or `~/.codex`.
struct AgentSessionSandbox {
    static let pid: Int32 = 4242
    /// The pid fixtures' `startedAt` (2026-11-20 09:00:00 UTC).
    static let processStart = Date(timeIntervalSince1970: 1_795_165_200)
    static let sessionID = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    /// The pid fixtures' `cwd`.
    static let fixtureCwd = "/Volumes/Work/sample-app"
    static let marker = "KITE-GUARD-MARKER-7Q2"
    static let cwdPlaceholder = "__CWD__"
    static let codexDay = ["2026", "11", "20"]

    let root: TemporaryDirectory
    let claude: URL
    let codex: URL

    init() throws {
        root = try TemporaryDirectory()
        claude = root.url.appending(path: "claude-config", directoryHint: .isDirectory)
        codex = root.url.appending(path: "codex-home", directoryHint: .isDirectory)
    }

    var directories: AgentConfigDirectories {
        AgentConfigDirectories(claude: claude, codex: codex)
    }

    static func fixture(_ name: String) throws -> URL {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures/AgentSessions")
        return try #require(url, "fixture \(name)")
    }

    static func claudeProcess(startedAt: Date = processStart) -> AgentProcessIdentity {
        AgentProcessIdentity(pid: pid, startedAt: startedAt, kind: .claude)
    }

    static func codexProcess() -> AgentProcessIdentity {
        AgentProcessIdentity(pid: pid, startedAt: processStart, kind: .codex)
    }

    func installPid(_ fixture: String) throws {
        try copy(fixture, to: claude.appending(path: "sessions").appending(path: "\(Self.pid).json"))
    }

    /// A pid fixture with its `cwd` replaced.
    func installPid(_ fixture: String, cwd: String) throws {
        let data = try Data(contentsOf: Self.fixture(fixture))
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["cwd"] = cwd
        let file = claude.appending(path: "sessions").appending(path: "\(Self.pid).json")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: object).write(to: file)
    }

    /// The transcript at `projects/<folder>/<sessionId>.jsonl`; `folder` defaults to the encoded fixture cwd.
    @discardableResult
    func installTranscript(_ fixture: String, folder: String = "-Volumes-Work-sample-app") throws -> URL {
        let file = claude.appending(path: "projects").appending(path: folder).appending(path: "\(Self.sessionID).jsonl")
        try copy(fixture, to: file)
        return file
    }

    func installCatalog() throws {
        try copy("model-catalog.json", to: claude.appending(path: "cache/model-catalog/sample.json"))
    }

    /// The rollout in `sessions/2026/11/20/`, its `__CWD__` replaced with `cwd`.
    func installRollout(_ fixture: String, named name: String, cwd: String) throws {
        let text = try String(contentsOf: Self.fixture(fixture), encoding: .utf8)
            .replacingOccurrences(of: Self.cwdPlaceholder, with: cwd)
        let folder = Self.codexDay.reduce(codex.appending(path: "sessions")) { $0.appending(path: $1) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: folder.appending(path: name))
    }

    /// A rollout of `lines` in the same folder, last written at `modified`.
    func installRollout(lines: [String], named name: String, modified: Date) throws {
        let folder = Self.codexDay.reduce(codex.appending(path: "sessions")) { $0.appending(path: $1) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: name)
        try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
    }

    func reader(
        fileReader: any AgentSessionFileReading = FileHandleAgentSessionFileReader(),
        log: any AgentSessionFactsLogging = RecordingFactsLog()
    ) -> AgentSessionFactsReader {
        let directories = directories
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        return AgentSessionFactsReader(
            configDirectories: { directories },
            claudeLocator: locator(fileReader: fileReader, log: log),
            fileReader: fileReader, log: log, calendar: calendar
        )
    }

    /// The locator over this sandbox: no override, no process folder, the sandbox's Claude folder as the login-shell
    /// value, and the sandbox root as the home folder (so `~/.claude` is `<root>/.claude`, never the real one).
    func locator(
        override: URL? = nil,
        processFolder: URL? = nil,
        environment: FixedProcessEnvironment? = nil,
        fileReader: any AgentSessionFileReading = FileHandleAgentSessionFileReader(),
        log: any AgentSessionFactsLogging = RecordingFactsLog()
    ) -> ClaudeSessionLocator {
        let claude = claude
        return ClaudeSessionLocator(
            overrideFolder: { override }, loginShellFolder: { claude }, homeDirectory: root.url,
            environmentReader: environment ?? FixedProcessEnvironment(folder: processFolder),
            fileReader: fileReader, log: log
        )
    }

    private func copy(_ fixture: String, to destination: URL) throws {
        try FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try FileManager.default.copyItem(at: Self.fixture(fixture), to: destination)
    }
}
