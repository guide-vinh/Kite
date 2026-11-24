import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// The pure parts of the session facts reader (step 52).
struct AgentSessionFactsPartsTests {
    @Test func configDirectoriesFollowTheToolsVariables() {
        let home = URL(filePath: "/home-for-test", directoryHint: .isDirectory)
        let fallback = AgentConfigDirectories(environment: [:], homeDirectory: home)
        #expect(fallback.claude.path(percentEncoded: false) == "/home-for-test/.claude/")
        #expect(fallback.codex.path(percentEncoded: false) == "/home-for-test/.codex/")
        let set = AgentConfigDirectories(
            environment: ["CLAUDE_CONFIG_DIR": "/cfg/claude", "CODEX_HOME": "relative/codex"], homeDirectory: home
        )
        #expect(set.claude.path(percentEncoded: false) == "/cfg/claude/")
        #expect(set.codex.path(percentEncoded: false) == "/home-for-test/.codex/", "a relative value is ignored")
    }

    @Test(arguments: [
        ("/Volumes/Work/sample-app", "-Volumes-Work-sample-app"),
        ("/Volumes/Work/My App_2.0", "-Volumes-Work-My-App-2-0"),
        ("/Volumes/Tiếng Việt", "-Volumes-Ti-ng-Vi-t"),
        ("/Volumes/a😀", "-Volumes-a--"),
    ])
    func projectFolderNameEncodesEveryOtherUnit(cwd: String, name: String) {
        #expect(ClaudeProjectFolder.name(forWorkingDirectory: cwd) == name)
    }

    @Test func projectFolderNameHasALengthLimit() {
        let limit = ProcessKitLimits.claudeProjectFolderNameMaxLength
        #expect(ClaudeProjectFolder.name(forWorkingDirectory: String(repeating: "a", count: limit)) != nil)
        #expect(ClaudeProjectFolder.name(forWorkingDirectory: String(repeating: "a", count: limit + 1)) == nil)
    }

    @Test(arguments: ["../x", "a/b", "", "id with space", "x.jsonl"])
    func unsafeSessionIDsAreRefused(id: String) {
        #expect(!ClaudeProjectFolder.isSafeSessionID(id))
    }

    @Test func statusMapping() {
        #expect(ClaudeStatusMapping.status("busy", waitingFor: nil) == .working)
        #expect(ClaudeStatusMapping.status("idle", waitingFor: nil) == .idle)
        #expect(ClaudeStatusMapping.status("waiting", waitingFor: nil) == .waiting(.other))
        #expect(ClaudeStatusMapping.status("sleeping", waitingFor: nil) == nil)
        #expect(ClaudeStatusMapping.status(nil, waitingFor: nil) == nil)
        #expect(ClaudeStatusMapping.status(.idle, transcriptFailed: true) == .failed)
        #expect(ClaudeStatusMapping.status(nil, transcriptFailed: true) == .failed)
        #expect(ClaudeStatusMapping.status(.waiting(.permission), transcriptFailed: true) == .waiting(.permission))
    }

    @Test func recordedTimesInEveryForm() throws {
        let decoder = JSONDecoder()
        let milliseconds = try decoder.decode(AgentRecordedTime.self, from: Data("1795165200500".utf8))
        #expect(milliseconds.date == Date(timeIntervalSince1970: 1_795_165_200.5))
        let iso = try decoder.decode(AgentRecordedTime.self, from: Data(#""2026-11-20T09:00:00Z""#.utf8))
        #expect(iso.date == Date(timeIntervalSince1970: 1_795_165_200))
        let other = try decoder.decode(AgentRecordedTime.self, from: Data("true".utf8))
        #expect(other.date == nil)
    }

    @Test func catalogMatchesADatedID() {
        let catalog = ClaudeModelCatalog(windows: ["claude-haiku-4-5-20251001": 200_000, "claude-opus-5-5": 1_000_000])
        #expect(catalog.window(forModel: "claude-opus-5-5") == 1_000_000)
        #expect(catalog.window(forModel: "claude-haiku-4-5") == 200_000)
        #expect(catalog.window(forModel: "claude-opus-5") == nil)
        #expect(catalog.window(forModel: "claude-haiku-4-5-beta") == nil)
    }

    @Test func catalogOfAnotherShapeIsNil() {
        #expect(ClaudeModelCatalog(data: Data(#"{"models":[]}"#.utf8)) == nil)
    }

    @Test func linesDropThePartialFirstOneAndSkipMalformedOnes() {
        let data = Data("tail of a line\"}\n{\"type\":\"a\"}\nnot json\n{\"type\":\"b\"}\n{\"type\":\"c".utf8)
        let lines = JSONLinesDecoding<ClaudeTranscriptEntry>(data, dropsFirstLine: true)
        #expect(lines.entries.map(\.type) == ["a", "b"])
        #expect(lines.skipped == 2)
        let whole = JSONLinesDecoding<ClaudeTranscriptEntry>(Data("{\"type\":\"a\"}\n".utf8), dropsFirstLine: false)
        #expect(whole.entries.count == 1)
    }

    @Test func aToolResultClosesOnlyItsOwnCall() {
        let entries = [
            Self.assistant(blocks: [("tool_use", "Read", "t1", nil), ("tool_use", "Bash", "t2", nil)]),
            Self.user(blocks: [("tool_result", nil, nil, "t2")]),
        ]
        #expect(ClaudeTranscriptSummarizer.summary(of: entries).currentTool == "Read")
    }

    private typealias Block = (type: String, name: String?, id: String?, toolUseId: String?)

    private static func assistant(blocks: [Block]) -> ClaudeTranscriptEntry {
        entry("assistant", blocks: blocks)
    }

    private static func user(blocks: [Block]) -> ClaudeTranscriptEntry {
        entry("user", blocks: blocks)
    }

    private static func entry(_ type: String, blocks: [Block]) -> ClaudeTranscriptEntry {
        let content = ClaudeContentBlocks(blocks: blocks.map {
            ClaudeContentBlock(type: $0.type, name: $0.name, id: $0.id, toolUseId: $0.toolUseId)
        })
        let message = ClaudeTranscriptMessage(model: "m", stopReason: nil, usage: nil, content: content)
        return ClaudeTranscriptEntry(
            type: type, subtype: nil, isSidechain: false, timestamp: nil, isApiErrorMessage: nil, message: message
        )
    }
}
