import CoreKit
import Foundation
@testable import Kite
import Testing

/// `ChatViewModel`'s row actions over fakes: expanding a tool call, "Show All", links, images, copy.
@MainActor
struct ChatViewModelRowTests {
    private typealias F = ChatViewModelFixture

    private static func tool(_ id: String, name: String = "Bash", summary: String = "make lint") -> ChatItem {
        ChatItem(id: "tool:\(id)", kind: .toolCall(ChatToolCall(
            id: id, name: name, summary: summary, inputRef: F.ref(100), status: .ok,
            resultPreview: "ok", resultRef: F.ref(200)
        )))
    }

    @Test func expandingAToolCallReadsItsInputOnce() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        fixture.reader?.setInput("{\n  \"command\" : \"make lint\"\n}", at: F.ref(100))
        _ = await fixture.send(ChatTranscriptDelta(inserted: [Self.tool("t1")], reset: true))
        let chat = fixture.chat
        await chat.toggleExpanded("tool:t1")?.value
        #expect(chat.isExpanded("tool:t1"))
        #expect(chat.details["tool:t1"]?.input == .loaded(text: "{\n  \"command\" : \"make lint\"\n}", isCut: false))
        #expect(chat.toggleExpanded("tool:t1") == nil, "collapsing reads nothing")
        #expect(!chat.isExpanded("tool:t1"))
        #expect(chat.toggleExpanded("tool:t1") == nil, "the input is read once")
    }

    @Test func showAllReadsTheWholeResultOrSaysItIsUnavailable() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        fixture.reader?.setResult("line 1\nline 2", at: F.ref(200))
        _ = await fixture.send(ChatTranscriptDelta(
            inserted: [Self.tool("t1"), ChatItem(id: "tool:t2", kind: .toolCall(ChatToolCall(
                id: "t2", name: "Bash", summary: "ls", status: .ok, resultPreview: "a", resultRef: F.ref(300)
            )))],
            reset: true
        ))
        await fixture.chat.showFullResult("tool:t1")?.value
        await fixture.chat.showFullResult("tool:t2")?.value
        #expect(fixture.chat.details["tool:t1"]?.fullResult == .loaded(text: "line 1\nline 2", isCut: false))
        #expect(fixture.chat.details["tool:t2"]?.fullResult == .unavailable)
    }

    @Test func fileMentionsUnderTheFolderBecomeLinksThatOpenAtTheLine() async throws {
        let fixture = F(files: ["/work/demo/Sources/Gauge.swift", "/work/demo/renders/after.png"])
        _ = await fixture.openAndStream()
        var opened: [ChatFileLink] = []
        fixture.chat.onOpenFile = { opened.append($0) }
        let markdown = "See `Sources/Gauge.swift:48`, `missing.swift` and `renders/after.png`.\n```\n`Sources/Gauge.swift`\n```"
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.text("t1", markdown)], reset: true))
        #expect(await Poll.until { fixture.chat.linkedTexts["t1"] != nil })
        let linked = try #require(fixture.chat.linkedTexts["t1"])
        #expect(linked.links.keys.sorted() == ["Sources/Gauge.swift:48", "renders/after.png"])
        #expect(linked.imageFiles == [URL(filePath: "/work/demo/renders/after.png")])
        #expect(linked.markdown.contains("`missing.swift`"))
        #expect(linked.markdown.hasSuffix("```\n`Sources/Gauge.swift`\n```"), "code blocks are left alone")
        try fixture.chat.linkClicked(
            #require(URL(string: ChatLinkedMarkdown.url(for: "Sources/Gauge.swift:48"))), in: "t1"
        )
        #expect(opened == [ChatFileLink(url: URL(filePath: "/work/demo/Sources/Gauge.swift"), line: 48)])
        try fixture.chat.linkClicked(#require(URL(string: "https://example.invalid")), in: "t1")
        #expect(opened.count == 1, "a web link opens nothing")
    }

    @Test func aFileToolsPathIsALinkAndAnImageFileIsShown() async throws {
        let fixture = F(files: ["/work/demo/Sources/Gauge.swift", "/work/demo/out.png"])
        _ = await fixture.openAndStream()
        _ = await fixture.send(ChatTranscriptDelta(inserted: [
            Self.tool("r1", name: "Read", summary: "/work/demo/Sources/Gauge.swift"),
            Self.tool("w1", name: "Write", summary: "/work/demo/out.png"),
            Self.tool("b1", name: "Bash", summary: "/work/demo/Sources/Gauge.swift"),
            Self.tool("r2", name: "Read", summary: "/elsewhere/Secret.swift"),
        ], reset: true))
        #expect(await Poll.until { fixture.chat.toolLinks.count == 2 })
        let write = try #require(fixture.chat.toolLinks["tool:w1"])
        #expect(fixture.chat.toolLinks["tool:r1"]?.url == URL(filePath: "/work/demo/Sources/Gauge.swift"))
        #expect(fixture.chat.toolLinks["tool:b1"] == nil, "a command is not a path")
        #expect(fixture.chat.toolLinks["tool:r2"] == nil, "outside the session's folder")
        guard case let .toolCall(call) = fixture.chat.item("tool:w1")?.kind else {
            Issue.record("no write row")
            return
        }
        #expect(ChatToolImages.keys(of: call, link: write) == [.file(URL(filePath: "/work/demo/out.png"))])
    }

    @Test func transcriptImagesDecodeToThumbnailsAndOpenAtFullSize() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let image = ChatImageRef(
            location: F.ref(10, [1]), mediaType: "image/png", byteCount: 900, pixelWidth: 900, pixelHeight: 30
        )
        fixture.reader?.setImage(Data(repeating: 7, count: 900), at: image.location)
        var shown: [(DecodedImage, String)] = []
        fixture.chat.onOpenImage = { shown.append(($0, $1)) }
        await fixture.chat.images.load(.transcript(image))?.value
        guard case let .loaded(thumbnail) = fixture.chat.images.state(of: .transcript(image)) else {
            Issue.record("not decoded")
            return
        }
        #expect(thumbnail.pixelWidth == Limits.chatThumbnailMaxPixelSize)
        await fixture.chat.openImage(.transcript(image), name: "Image 1").value
        #expect(shown.map(\.0.pixelWidth) == [900])
        #expect(shown.map(\.1) == ["Image 1"])
        #expect(fixture.decoder.maxPixelSizes == [Limits.chatThumbnailMaxPixelSize, nil])
    }

    @Test func copyWritesTheCodeToThePasteboard() {
        let fixture = F()
        fixture.chat.copy("let inset = lineWidth / 2")
        #expect(fixture.pasteboard.written == ["let inset = lineWidth / 2"])
    }
}
