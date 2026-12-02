import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// The chat builder on invented lines: turns, tool results, slash commands, titles and line filtering.
struct ChatTranscriptBuilderTests {
    private typealias L = ChatLines

    private func build(_ texts: [String]) -> (ChatTranscriptBuilder, ChatTranscriptDelta) {
        var builder = ChatTranscriptBuilder()
        let delta = builder.append(L.lines(texts))
        return (builder, delta)
    }

    @Test func assistantLinesOfOneMessageMergeIntoOneTurn() {
        let texts = [
            L.user("u1", parent: nil, content: "Rename the helper"),
            L.assistant("a1", parent: "u1", message: "msg_1", block: ["type": "thinking", "thinking": "abc"]),
            L.assistant("a2", parent: "a1", message: "msg_1", block: L.text("First part.")),
            L.assistant("a3", parent: "a2", message: "msg_1", block: L.text("Second part.")),
            L.assistant("a4", parent: "a3", message: "msg_1", block: L.toolUse("toolu_1", name: "Read", input: [
                "file_path": "/work/demo/Sources/Helper.swift",
            ])),
            L.assistant("a5", parent: "a4", message: "msg_1", block: L.text("After the tool.")),
            L.assistant("a6", parent: "a5", message: "msg_2", block: L.text("A new message.")),
        ]
        let (builder, delta) = build(texts)
        let toolLine = L.lines(texts)[4]
        let inputRef = ChatContentRef(lineOffset: toolLine.offset, lineLength: toolLine.bytes.count, blockPath: [0])
        #expect(builder.items.map(\.kind) == [
            .userPrompt(text: "Rename the helper", images: []),
            .thinking(characterCount: 3, isRedacted: false),
            .assistantText(markdown: "First part.\n\nSecond part."),
            .toolCall(ChatToolCall(
                id: "toolu_1", name: "Read", summary: "/work/demo/Sources/Helper.swift", inputRef: inputRef
            )),
            .assistantText(markdown: "After the tool."),
            .assistantText(markdown: "A new message."),
        ])
        #expect(delta.inserted == builder.items)
        #expect(delta.updated.isEmpty, "a merge inside one batch is an insert")
    }

    @Test func aTextBlockInALaterBatchUpdatesTheTurn() {
        var builder = ChatTranscriptBuilder()
        _ = builder.append(L.lines([L.assistant("a1", parent: nil, message: "m", block: L.text("One."))]))
        let delta = builder.append(L.lines([L.assistant("a2", parent: "a1", message: "m", block: L.text("Two."))]))
        #expect(delta.inserted.isEmpty)
        #expect(delta.updated.map(\.kind) == [.assistantText(markdown: "One.\n\nTwo.")])
        #expect(delta.updated.map(\.id) == ["text:a1:0"])
    }

    @Test func redactedThinkingKeepsNoText() {
        let (builder, _) = build([
            L.assistant("a1", parent: nil, message: "m", block: ["type": "thinking", "thinking": "", "signature": "s"]),
            L.assistant("a2", parent: "a1", message: "m", block: ["type": "redacted_thinking", "data": "opaque"]),
        ])
        #expect(builder.items.map(\.kind) == [
            .thinking(characterCount: 0, isRedacted: true), .thinking(characterCount: 0, isRedacted: true),
        ])
    }

    @Test(arguments: [
        ("Read", ["file_path": "/work/a.swift", "limit": "10"], "/work/a.swift"),
        ("Bash", ["command": "swift build\nswift test", "description": "Build"], "swift build"),
        ("Grep", ["pattern": "TODO", "path": "/work"], "TODO"),
        ("WebFetch", ["url": "https://example.invalid/doc", "prompt": "Summarize"], "https://example.invalid/doc"),
        (
            "Agent",
            ["description": "Survey the parsers", "prompt": "Long brief", "subagent_type": "general"],
            "Survey the parsers"
        ),
        ("Custom", ["zeta": "last", "alpha": "  \n first line \nsecond"], "first line"),
    ])
    func toolSummaryIsOneLineFromTheInput(tool: String, input: [String: String], summary: String) {
        let (builder, _) = build([L.assistant(
            "a1",
            parent: nil,
            message: "m",
            block: L.toolUse("t", name: tool, input: input)
        )])
        guard case let .toolCall(call) = builder.items.first?.kind else {
            Issue.record("no tool call")
            return
        }
        #expect(call.summary == summary)
        #expect(call.status == .running)
    }

    @Test func aLongSummaryIsCapped() {
        let long = String(repeating: "x", count: ChatTranscriptLimits.toolSummaryMaxCharacters + 50)
        #expect(ChatToolSummary.text(for: ClaudeChatToolInput(strings: ["command": long])).count
            == ChatTranscriptLimits.toolSummaryMaxCharacters + 1)
    }

    @Test func slashCommandsAndTheirOutputAreSystemNotes() {
        let command = "<command-name>/model</command-name>\n<command-message>model</command-message>\n"
            + "<command-args>opus</command-args>"
        let (builder, _) = build([
            L.user("u1", parent: nil, content: command),
            L.user("u2", parent: "u1", content: "<local-command-stdout>Set model to opus</local-command-stdout>"),
            L.system("s1", parent: "u2", subtype: "local_command", extra: [
                "content": "<command-name>/clear</command-name><command-args></command-args>",
            ]),
            L.user("u3", parent: "s1", content: "<local-command-caveat>Caveat</local-command-caveat>", extra: [
                "isMeta": true,
            ]),
        ])
        #expect(builder.items.map(\.kind) == [
            .systemNote(kind: .localCommand, text: "/model opus"),
            .systemNote(kind: .commandOutput, text: "Set model to opus"),
            .systemNote(kind: .localCommand, text: "/clear"),
        ])
    }

    @Test func systemSubtypesBecomeNotesAndErrors() {
        let (builder, _) = build([
            L.system("s1", parent: nil, subtype: "turn_duration", extra: ["durationMs": 4200, "messageCount": 3]),
            L.system("s2", parent: "s1", subtype: "informational", extra: ["content": "Heads up"]),
            L.system("s3", parent: "s2", subtype: "api_error", extra: ["content": "Overloaded"]),
            L.system("s4", parent: "s3", subtype: "away_summary", extra: ["content": "While away"]),
            L.assistant("a1", parent: "s4", message: "m", block: L.text("Rate limited"), extra: [
                "isApiErrorMessage": true,
            ]),
        ])
        #expect(builder.items.map(\.kind) == [
            .systemNote(kind: .turnDuration(milliseconds: 4200), text: nil),
            .systemNote(kind: .informational, text: "Heads up"),
            .apiError(text: "Overloaded"),
            .systemNote(kind: .other(subtype: "away_summary"), text: "While away"),
            .apiError(text: "Rate limited"),
        ])
    }

    @Test func titlesComeFromTitleRecordsAndTheCustomTitleWins() {
        var builder = ChatTranscriptBuilder()
        let first = builder.append(L.lines([L.json(["type": "ai-title", "aiTitle": "Fix the parser"])]))
        #expect(first.title == "Fix the parser")
        let second = builder.append(L.lines([L.json(["type": "custom-title", "customTitle": "Parser work"])]))
        #expect(second.title == "Parser work")
        let third = builder.append(L.lines([L.json(["type": "ai-title", "aiTitle": "Something else"])]))
        #expect(third.title == nil, "the custom title still wins, so nothing changed")
        #expect(builder.items.isEmpty)
    }

    @Test func metaAndSidechainLinesAreHidden() {
        let (builder, _) = build([
            L.user("u1", parent: nil, content: "Injected context", extra: ["isMeta": true]),
            L.user("u2", parent: "u1", content: "Subagent prompt", extra: ["isSidechain": true]),
            L.assistant(
                "a1",
                parent: "u2",
                message: "m",
                block: L.text("Subagent answer"),
                extra: ["isSidechain": true]
            ),
            L.user("u3", parent: "u1", content: "Shown"),
            L.user("u3", parent: "u1", content: "Shown"),
        ])
        #expect(builder.items.map(\.kind) == [.userPrompt(text: "Shown", images: [])])
        #expect(builder.stats.hidden == 4, "meta, two sidechain lines and one duplicate")
    }

    @Test func unknownTypesAndBlocksAreUnsupported() {
        let (builder, _) = build([
            L.json(["type": "brand-new-record", "uuid": "n1"]),
            L.assistant("a1", parent: nil, message: "m", block: ["type": "server_tool_use", "id": "s"]),
            L.assistant("a2", parent: "a1", message: "m", block: ["type": "text"]),
        ])
        #expect(builder.items.map(\.kind) == [
            .unsupported(type: "brand-new-record"), .unsupported(type: "server_tool_use"), .unsupported(type: "text"),
        ])
        #expect(builder.stats.unknown == 1)
    }

    @Test func malformedLinesAreSkippedAndCounted() {
        let (builder, _) = build([
            #"{"type":"user","uuid":"u1","message":{"content":"cut off here"#,
            "not json at all",
            #"["type","user"]"#,
            L.user("u2", parent: nil, content: "Whole line"),
        ])
        #expect(builder.items.map(\.kind) == [.userPrompt(text: "Whole line", images: [])])
        #expect(builder.stats.malformed == 3)
        #expect(builder.stats.decoded == 1)
    }

    @Test func bookkeepingLinesAreNeverDecoded() {
        // Each would fail to decode (cut off): counted as skipped, not malformed, so no decode was attempted.
        let (builder, _) = build([
            #"{"type":"api-request","request":{"messages":[{"role":"user","content":"#,
            #"{"type":"api-request-blob","blob":"#,
            #"{"parentUuid":"u0","attachment":{"type":"hook_success"},"type":"attachment","x":"#,
            #"{"type":"file-history-snapshot","snapshot":"#,
            #"{"type":"last-prompt","lastPrompt":"#,
            #"{"type":"queue-operation","operation":"#,
            #"{"type":"session-owner","owner":"#,
        ])
        #expect(builder.items.isEmpty)
        #expect(builder.stats.skipped == 7)
        #expect(builder.stats.malformed == 0)
        #expect(builder.stats.decoded == 0)
    }

    @Test func aNestedBookkeepingTypeDoesNotHideAConversationLine() {
        let (builder, _) = build([
            L.assistant("a1", parent: nil, message: "m", block: L.toolUse("t", name: "Tool", input: [
                "type": "attachment", "url": "https://example.invalid",
            ])),
        ])
        #expect(builder.items.count == 1)
        #expect(builder.stats.skipped == 0)
    }
}
