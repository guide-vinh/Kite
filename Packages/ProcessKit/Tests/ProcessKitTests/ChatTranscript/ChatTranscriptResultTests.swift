import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// Tool results, images and compaction in the chat builder (invented lines).
struct ChatTranscriptResultTests {
    private typealias L = ChatLines

    private static func call(_ item: ChatItem?) -> ChatToolCall? {
        guard case let .toolCall(call) = item?.kind else {
            return nil
        }
        return call
    }

    private func runTool(
        _ name: String, result: [String: Any], extra: [String: Any] = [:]
    ) -> (ChatTranscriptBuilder, ChatTranscriptDelta) {
        var builder = ChatTranscriptBuilder()
        _ = builder.append(L.lines([
            L.assistant(
                "a1",
                parent: nil,
                message: "m",
                block: L.toolUse("toolu_1", name: name, input: ["command": "ls"])
            ),
        ]))
        let delta = builder.append(L.lines(
            [L.user("u1", parent: "a1", content: [result], extra: extra)],
            startingAt: 500
        ))
        return (builder, delta)
    }

    @Test func aResultUpdatesItsToolCallInsteadOfAddingARow() throws {
        let (builder, delta) = runTool("Bash", result: L.toolResult("toolu_1", content: "file-a\nfile-b"))
        #expect(delta.inserted.isEmpty)
        #expect(delta.updated.map(\.id) == ["tool:toolu_1"])
        let call = try #require(Self.call(builder.items.first))
        #expect(builder.items.count == 1)
        #expect(call.status == .ok)
        #expect(call.resultPreview == "file-a\nfile-b")
        #expect(call.resultRef == nil, "the whole text is the preview")
    }

    @Test func anErrorResultIsAnError() throws {
        let (builder, _) = runTool("Bash", result: L.toolResult("toolu_1", content: "No such file", isError: true))
        #expect(try #require(Self.call(builder.items.first)).status == .error)
    }

    @Test func anInterruptedBashCallIsInterrupted() throws {
        let (builder, _) = runTool(
            "Bash", result: L.toolResult("toolu_1", content: "partial"),
            extra: ["toolUseResult": ["stdout": "partial", "stderr": "", "interrupted": true, "isImage": false]]
        )
        #expect(try #require(Self.call(builder.items.first)).status == .interrupted)
    }

    @Test func aStringToolUseResultIsIgnored() throws {
        let (builder, _) = runTool(
            "Bash", result: L.toolResult("toolu_1", content: "Error: denied", isError: true),
            extra: ["toolUseResult": "Error: denied"]
        )
        #expect(try #require(Self.call(builder.items.first)).status == .error)
    }

    @Test func theUserInterruptingMarksRunningToolsInterrupted() throws {
        var builder = ChatTranscriptBuilder()
        _ = builder.append(L.lines([
            L.assistant("a1", parent: nil, message: "m", block: L.toolUse("toolu_1", name: "Bash", input: [:])),
        ]))
        let delta = builder.append(L.lines([
            L.user("u1", parent: "a1", content: [L.text("[Request interrupted by user]")]),
        ]))
        #expect(try #require(Self.call(builder.items.first)).status == .interrupted)
        #expect(delta.updated.map(\.id) == ["tool:toolu_1"])
        #expect(delta.inserted.map(\.kind) == [.systemNote(kind: .interruption, text: "[Request interrupted by user]")])
    }

    @Test func aLongResultKeepsAPreviewAndAReference() throws {
        let long = (1 ... 100).map { "line \($0)" }.joined(separator: "\n")
        let (builder, _) = runTool("Bash", result: L.toolResult("toolu_1", content: [L.text(long)]))
        let call = try #require(Self.call(builder.items.first))
        let preview = try #require(call.resultPreview)
        #expect(preview.split(separator: "\n").count == ChatTranscriptLimits.toolResultPreviewMaxLines)
        let reference = try #require(call.resultRef)
        #expect(reference.lineOffset == 500)
        #expect(reference.blockPath == [0])
    }

    @Test func anEditResultCarriesItsPatch() throws {
        let patch: [[String: Any]] = [[
            "oldStart": 3, "oldLines": 1, "newStart": 3, "newLines": 1, "lines": ["-let a = 1", "+let a = 2"],
        ]]
        let (builder, _) = runTool(
            "Edit", result: L.toolResult("toolu_1", content: "The file has been updated."),
            extra: ["toolUseResult": ["filePath": "/work/a.swift", "oldString": "1", "structuredPatch": patch]]
        )
        let call = try #require(Self.call(builder.items.first))
        #expect(call.editPatch == ChatEditPatch(
            hunks: [ChatEditHunk(
                oldStart: 3,
                oldLines: 1,
                newStart: 3,
                newLines: 1,
                lines: ["-let a = 1", "+let a = 2"]
            )],
            isTruncated: false
        ))
    }

    @Test func aPatchIsCappedByLines() {
        let lines = (0 ..< ChatTranscriptLimits.editPatchMaxLines).map { "+\($0)" }
        let hunk = ClaudeChatPatchHunk(oldStart: 1, oldLines: 0, newStart: 1, newLines: lines.count, lines: lines)
        let patch = ChatEditPatchConversion.patch(from: [hunk, hunk])
        #expect(patch.hunks.count == 1)
        #expect(patch.isTruncated)
        #expect(!ChatEditPatchConversion.patch(from: [hunk]).isTruncated)
    }

    @Test func aResultWhoseCallIsBeforeTheReadStartIsCounted() {
        var builder = ChatTranscriptBuilder()
        let delta = builder.append(L.lines([L.user(
            "u1",
            parent: "gone",
            content: [L.toolResult("toolu_9", content: "x")]
        )]))
        #expect(delta.isEmpty)
        #expect(builder.stats.orphanResults == 1)
    }

    @Test func pastedImagesAreReferencesWithTheirHeaderSize() throws {
        let content: [[String: Any]] = [
            L.text("Compare [Image #1] and [Image #2]"),
            L.image(L.pngBase64, mediaType: "image/png"),
            L.image(L.jpegBase64, mediaType: "image/jpeg"),
        ]
        var builder = ChatTranscriptBuilder()
        let line = L.user("u1", parent: nil, content: content)
        _ = builder.append(L.lines([line], startingAt: 42))
        guard case let .userPrompt(text, images) = builder.items.first?.kind else {
            Issue.record("no prompt")
            return
        }
        #expect(text == "Compare [Image #1] and [Image #2]")
        let location = { ChatContentRef(lineOffset: 42, lineLength: line.utf8.count, blockPath: [$0]) }
        let png = try #require(Data(base64Encoded: L.pngBase64))
        let jpeg = try #require(Data(base64Encoded: L.jpegBase64))
        #expect(images == [
            ChatImageRef(
                location: location(1),
                mediaType: "image/png",
                byteCount: png.count,
                pixelWidth: 3,
                pixelHeight: 2
            ),
            ChatImageRef(
                location: location(2),
                mediaType: "image/jpeg",
                byteCount: jpeg.count,
                pixelWidth: 7,
                pixelHeight: 5
            ),
        ])
        #expect(!String(describing: builder.items).contains(L.pngBase64.prefix(24)), "no pixels in the items")
    }

    @Test func imagesInAToolResultAreReferences() throws {
        let content: [[String: Any]] = [L.text("Screenshot"), L.image(L.pngBase64, mediaType: "image/png")]
        let (builder, _) = runTool("Read", result: L.toolResult("toolu_1", content: content))
        let call = try #require(Self.call(builder.items.first))
        #expect(call.images.map(\.location.blockPath) == [[0, 1]])
        #expect(call.images.first?.pixelWidth == 3)
        #expect(call.resultPreview == "Screenshot")
    }

    @Test func compactionShowsABoundaryAndItsSummary() {
        var builder = ChatTranscriptBuilder()
        _ = builder.append(L.lines([
            L.user("u1", parent: nil, content: "Before"),
            L.system("c1", parent: nil, subtype: "compact_boundary", extra: [
                "logicalParentUuid": "u1", "compactMetadata": ["trigger": "auto", "preTokens": 150_000],
            ]),
        ]))
        let delta = builder.append(L.lines([
            L.user("u2", parent: "c1", content: "This session is being continued. Summary: parser work.", extra: [
                "isCompactSummary": true, "isVisibleInTranscriptOnly": true,
            ]),
            L.user("u3", parent: "u2", content: "After"),
        ]))
        #expect(builder.items.map(\.kind) == [
            .userPrompt(text: "Before", images: []),
            .compactBoundary(summary: "This session is being continued. Summary: parser work."),
            .userPrompt(text: "After", images: []),
        ])
        #expect(delta.updated.map(\.id) == ["compact:c1"])
    }

    @Test func aSummaryWithoutItsBoundaryIsABoundary() {
        var builder = ChatTranscriptBuilder()
        _ = builder.append(L.lines([L.user("u2", parent: "c0", content: "Summary", extra: ["isCompactSummary": true])]))
        #expect(builder.items.map(\.kind) == [.compactBoundary(summary: "Summary")])
    }
}
