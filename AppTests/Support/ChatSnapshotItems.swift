import CoreKit
import Foundation

/// The invented items of the Chat renders (`ChatSnapshotSample`): a gauge-fixing session in the project `Lumen`.
struct ChatSnapshotItems {
    let project: URL
    let editID = "tool:toolu_edit"
    let inputID = "tool:toolu_input"
    let previewID = "tool:toolu_preview"
    let fullID = "tool:toolu_full"
    let compactionID = "compact:c1"

    private static let pasted = ChatImageRef(
        location: ChatContentRef(lineOffset: 10, lineLength: 900, blockPath: [1]), mediaType: "image/png",
        byteCount: 21000, pixelWidth: 360, pixelHeight: 240
    )
    private static let resultImage = ChatImageRef(
        location: ChatContentRef(lineOffset: 4000, lineLength: 900, blockPath: [0, 0]), mediaType: "image/png",
        byteCount: 38000, pixelWidth: 360, pixelHeight: 240
    )
    private static let inputRef = ChatContentRef(lineOffset: 6000, lineLength: 300, blockPath: [0])
    private static let fullRef = ChatContentRef(lineOffset: 7000, lineLength: 300, blockPath: [0])

    func prepare(_ reader: FakeChatTranscriptReader) throws {
        try reader.setImage(ChatSnapshotImages.gauge(width: 360, height: 240, fixed: false), at: Self.pasted.location)
        try reader.setImage(
            ChatSnapshotImages.gauge(width: 360, height: 240, fixed: true),
            at: Self.resultImage.location
        )
        reader.setInput("""
        {
          "command" : "swift test --filter GaugeTests",
          "description" : "Run the gauge tests",
          "timeout" : 120000
        }
        """, at: Self.inputRef)
        reader.setResult((1 ... 30).map { "Test case \($0) passed" }.joined(separator: "\n"), at: Self.fullRef)
    }

    private func path(_ relative: String) -> String {
        project.appending(path: relative).path(percentEncoded: false)
    }

    var conversation: [ChatItem] {
        [
            ChatItem(id: "u1", kind: .userPrompt(
                text: "The gauge on the dashboard clips at the top. Screenshot attached [Image #1]",
                images: [Self.pasted]
            )),
            ChatItem(id: "th1", kind: .thinking(characterCount: 412, isRedacted: false)),
            ChatItem(id: "t1", kind: .assistantText(markdown: """
            The arc is drawn with a **stroke** centred on the frame edge, so half the line falls outside. \
            I'll inset the path by half the line width.
            """)),
            ChatItem(id: "tool:toolu_read", kind: .toolCall(ChatToolCall(
                id: "toolu_read", name: "Read", summary: path("Sources/Widgets/GaugeView.swift"), status: .ok,
                resultPreview: "struct GaugeView {}"
            ))),
            ChatItem(id: editID, kind: .toolCall(ChatToolCall(
                id: "toolu_edit", name: "Edit", summary: path("Sources/Widgets/GaugeView.swift"), status: .ok,
                editPatch: ChatEditPatch(hunks: [ChatEditHunk(
                    oldStart: 46, oldLines: 2, newStart: 46, newLines: 4, lines: [
                        "     override func draw(_ dirtyRect: NSRect) {",
                        "-        let rect = bounds",
                        "+        let inset = lineWidth / 2",
                        "+        let rect = bounds.insetBy(dx: inset, dy: inset)",
                    ]
                )], isTruncated: false)
            ))),
            ChatItem(id: "tool:toolu_bash", kind: .toolCall(ChatToolCall(
                id: "toolu_bash", name: "Bash", summary: "swift test --filter GaugeTests", status: .ok,
                resultPreview: "Test run with 14 tests passed"
            ))),
            ChatItem(id: "tool:toolu_image", kind: .toolCall(ChatToolCall(
                id: "toolu_image", name: "Read", summary: path("renders/gauge-after.png"), status: .ok,
                images: [Self.resultImage]
            ))),
            ChatItem(id: "t2", kind: .assistantText(markdown: """
            Fixed. The arc now sits inside the frame at every size:

            ```swift
            let inset = lineWidth / 2
            let rect = bounds.insetBy(dx: inset, dy: inset)
            ```

            See `Sources/Widgets/GaugeView.swift:48` for the change, and `renders/gauge-after.png` for the render.
            """)),
        ]
    }

    var lateText: ChatItem {
        ChatItem(id: "t3", kind: .assistantText(markdown: "Running the linter next."))
    }

    var tools: [ChatItem] {
        [
            ChatItem(id: inputID, kind: .toolCall(ChatToolCall(
                id: "toolu_input", name: "Bash", summary: "swift test --filter GaugeTests", inputRef: Self.inputRef,
                status: .ok, resultPreview: "Test run with 14 tests passed"
            ))),
            ChatItem(id: previewID, kind: .toolCall(ChatToolCall(
                id: "toolu_preview", name: "Bash", summary: "make lint", status: .ok,
                resultPreview: (1 ... 15).map { "Linting file \($0) of 15" }.joined(separator: "\n"),
                resultRef: Self.fullRef
            ))),
            ChatItem(id: fullID, kind: .toolCall(ChatToolCall(
                id: "toolu_full", name: "Bash", summary: "swift test", status: .ok, resultPreview: "Test case 1 passed",
                resultRef: Self.fullRef
            ))),
            ChatItem(id: "tool:toolu_grep", kind: .toolCall(ChatToolCall(
                id: "toolu_grep", name: "Grep", summary: "insetBy", status: .running
            ))),
            ChatItem(id: "tool:toolu_fail", kind: .toolCall(ChatToolCall(
                id: "toolu_fail", name: "Bash", summary: "make lnt", status: .error,
                resultPreview: "make: *** No rule to make target 'lnt'.  Stop."
            ))),
            ChatItem(id: "tool:toolu_stop", kind: .toolCall(ChatToolCall(
                id: "toolu_stop", name: "WebSearch", summary: "SwiftUI arc stroke inset", status: .interrupted
            ))),
        ]
    }

    var notes: [ChatItem] {
        [
            ChatItem(id: "n1", kind: .systemNote(kind: .localCommand, text: "/model opus")),
            ChatItem(id: "n2", kind: .systemNote(kind: .commandOutput, text: "Set model to opus")),
            ChatItem(id: compactionID, kind: .compactBoundary(summary: """
            The user asked to fix the clipped gauge. The arc's stroke was centred on the frame edge; the path is now \
            inset by half the line width and the tests pass.
            """)),
            ChatItem(id: "n3", kind: .systemNote(kind: .turnDuration(milliseconds: 72000), text: nil)),
            ChatItem(id: "n4", kind: .systemNote(kind: .interruption, text: nil)),
            ChatItem(id: "n5", kind: .systemNote(kind: .informational, text: "Session resumed from an earlier run.")),
            ChatItem(id: "e1", kind: .apiError(text: "Overloaded: try again in a moment.")),
            ChatItem(id: "x1", kind: .unsupported(type: "widget_block")),
            ChatItem(id: "th2", kind: .thinking(characterCount: 0, isRedacted: true)),
        ]
    }
}
