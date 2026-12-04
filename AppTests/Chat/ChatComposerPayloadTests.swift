@testable import Kite
import Testing

/// CHATIMAGE: what the composer pastes at Claude Code's prompt: the message, a blank line, then each image path as one
/// shell word (escaped as the terminal types a dropped file).
struct ChatComposerPayloadTests {
    @Test func aMessageAloneIsPastedAsItIs() {
        #expect(ChatComposerPayload.text(message: "two\nlines", imagePaths: []) == "two\nlines")
    }

    @Test func nothingToSendIsNil() {
        #expect(ChatComposerPayload.text(message: nil, imagePaths: []) == nil)
    }

    @Test func pathsFollowTheMessageAfterABlankLine() {
        let text = ChatComposerPayload.text(message: "What is this?", imagePaths: ["/tmp/a.png", "/tmp/b.jpeg"])
        #expect(text == "What is this?\n\n/tmp/a.png /tmp/b.jpeg")
    }

    @Test func imagesAloneArePastedAsTheirPaths() {
        #expect(ChatComposerPayload.text(message: nil, imagePaths: ["/tmp/a.png"]) == "/tmp/a.png")
    }

    @Test func spacesAndShellMarksAreEscaped() {
        let text = ChatComposerPayload.text(message: nil, imagePaths: ["/Users/sample/My Shots/it's (1).png"])
        #expect(text == "/Users/sample/My\\ Shots/it\\'s\\ \\(1\\).png")
    }

    @Test func unicodeStaysAsItIs() {
        let path = "/Users/sample/Ảnh chụp/màn hình 😀.png"
        let text = ChatComposerPayload.text(message: "Xem ảnh", imagePaths: [path])
        #expect(text == "Xem ảnh\n\n/Users/sample/Ảnh\\ chụp/màn\\ hình\\ 😀.png")
    }

    @Test func aPathWithANewlineIsSingleQuoted() {
        let text = ChatComposerPayload.text(message: nil, imagePaths: ["/tmp/a\nb's.png"])
        #expect(text == "'/tmp/a\nb'\\''s.png'")
    }
}
