import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// Supervisor guard (S52, D1): the reader never decodes content. (a) No decoder of a transcript or rollout line
/// declares a content field. (b) A marker in every text, prompt, thinking, tool input and result field of the
/// fixtures never reaches the facts or the log.
struct AgentSessionFactsGuardTests {
    /// Keys that hold message text, prompts, tool input or output in the tools' files.
    private static let contentKeys: Set<String> = [
        "content", "text", "input", "prompt", "thinking", "result", "arguments", "output", "lastPrompt",
        "base_instructions", "toolUseResult",
    ]

    private static func keys<Key: CodingKey & CaseIterable>(_: Key.Type) -> Set<String> {
        Set(Key.allCases.map(\.stringValue))
    }

    @Test func noLineDecoderDeclaresAContentField() {
        let lineDecoders: [(String, Set<String>)] = [
            ("ClaudeTranscriptEntry", Self.keys(ClaudeTranscriptEntry.CodingKeys.self)),
            ("ClaudeTranscriptUsage", Self.keys(ClaudeTranscriptUsage.CodingKeys.self)),
            ("ClaudeContentBlock", Self.keys(ClaudeContentBlock.CodingKeys.self)),
            ("ClaudePidRecord", Self.keys(ClaudePidRecord.CodingKeys.self)),
            ("CodexRolloutLine", Self.keys(CodexRolloutLine.CodingKeys.self)),
            ("CodexRolloutPayload", Self.keys(CodexRolloutPayload.CodingKeys.self)),
            ("CodexTokenInfo", Self.keys(CodexTokenInfo.CodingKeys.self)),
            ("CodexTokenUsage", Self.keys(CodexTokenUsage.CodingKeys.self)),
            ("CodexRateLimits", Self.keys(CodexRateLimits.CodingKeys.self)),
            ("CodexRateLimitWindow", Self.keys(CodexRateLimitWindow.CodingKeys.self)),
        ]
        for (name, keys) in lineDecoders {
            #expect(keys.isDisjoint(with: Self.contentKeys), "\(name) declares \(keys.intersection(Self.contentKeys))")
        }
    }

    /// The account usage: percentages, window lengths, reset times and the limit's id, nothing of the plan or credits.
    @Test func theUsageDecodersDeclareOnlyTheWindows() {
        #expect(Self.keys(CodexRateLimits.CodingKeys.self) == ["limit_id", "primary", "secondary"])
        #expect(Self.keys(CodexRateLimitWindow.CodingKeys.self) == ["used_percent", "window_minutes", "resets_at"])
    }

    /// `message.content` is the one `content` key: it decodes only the blocks' kind, tool name and ids
    /// (`ClaudeContentBlock`, checked above), and a plain-string content (a prompt) decodes to no blocks.
    @Test func messageContentDecodesOnlyBlockKindsAndIDs() throws {
        let messageKeys = Self.keys(ClaudeTranscriptMessage.CodingKeys.self)
        #expect(messageKeys.intersection(Self.contentKeys) == ["content"])
        #expect(Self.keys(ClaudeContentBlock.CodingKeys.self) == ["type", "name", "id", "tool_use_id"])
        let prompt = Data(#"{"model":"m","content":"KITE-GUARD-MARKER-7Q2"}"#.utf8)
        let message = try JSONDecoder().decode(ClaudeTranscriptMessage.self, from: prompt)
        #expect(message.content?.blocks == [])
    }

    @Test(arguments: [
        ("pid-busy.json", "claude-working.jsonl"),
        ("pid-idle.json", "claude-idle.jsonl"),
        ("pid-idle.json", "claude-failed.jsonl"),
    ])
    func theMarkerNeverReachesTheFactsOrTheLog(pid: String, transcript: String) async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid(pid)
        try sandbox.installTranscript(transcript)
        try sandbox.installCatalog()
        let log = RecordingFactsLog()
        let facts = try #require(
            await sandbox.reader(log: log).facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        )
        #expect(facts.context != nil, "the fixture was read")
        #expect(!String(describing: facts).contains(AgentSessionSandbox.marker))
        #expect(!log.events.isEmpty)
        #expect(!String(describing: log.events).contains(AgentSessionSandbox.marker))
    }

    @Test func theMarkerNeverReachesCodexFacts() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let workspace = try sandbox.root.makeDirectory("workspace")
        try sandbox.installRollout(
            "codex-rollout.jsonl", named: "rollout-sample.jsonl", cwd: AgentSessionFactsReader.resolvedPath(workspace)
        )
        let log = RecordingFactsLog()
        let facts = try #require(
            await sandbox.reader(log: log).facts(for: AgentSessionSandbox.codexProcess(), workingDirectory: workspace)
        )
        #expect(!String(describing: facts).contains(AgentSessionSandbox.marker))
        #expect(!String(describing: log.events).contains(AgentSessionSandbox.marker))
    }
}
