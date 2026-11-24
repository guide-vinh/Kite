import AppKit
@testable import TerminalKit
import Testing

/// What a paste or a drop carries (A8, W2): file URLs before text (Finder adds the file's name as text), text before an
/// image, an image alone only for a paste.
@MainActor
struct TerminalTransferContentTests {
    private let pasteboard = TransferPasteboard.make()

    @Test func finderCopyOfFilesIsTheirPathsNotTheirName() {
        defer { pasteboard.releaseGlobally() }
        let urls = [URL(filePath: "/tmp/My File.png"), URL(filePath: "/tmp/b.txt")]
        TransferPasteboard.write(fileURLs: urls, name: "My File.png", to: pasteboard)
        let content = TerminalTransferContent.pasted(from: pasteboard)
        #expect(content == .fileURLs(urls))
        #expect(content?.typedText == #"/tmp/My\ File.png /tmp/b.txt "#)
        #expect(TerminalTransferContent.dropped(from: pasteboard) == .fileURLs(urls))
    }

    @Test func textWinsOverAnImage() {
        defer { pasteboard.releaseGlobally() }
        TransferPasteboard.writeImage(to: pasteboard, alsoText: "caption")
        #expect(TerminalTransferContent.pasted(from: pasteboard) == .text("caption"))
    }

    @Test func anImageAloneIsAPasteButNotADrop() {
        defer { pasteboard.releaseGlobally() }
        TransferPasteboard.writeImage(to: pasteboard)
        #expect(TerminalTransferContent.pasted(from: pasteboard) == .image)
        #expect(TerminalTransferContent.dropped(from: pasteboard) == nil)
        #expect(TerminalTransferContent.image.typedText == nil)
    }

    @Test func webURLsAndEmptyTextAreNothing() throws {
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        try pasteboard.writeObjects([#require(URL(string: "https://example.com")) as NSURL])
        #expect(TerminalTransferContent.dropped(from: pasteboard)?.isFileURLs != true) // Never typed as a path.
        pasteboard.clearContents()
        pasteboard.setString("", forType: .string)
        #expect(TerminalTransferContent.pasted(from: pasteboard) == nil)
    }
}
