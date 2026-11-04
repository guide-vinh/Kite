import Foundation
@testable import TerminalKit
import Testing

/// OSC 0 / 2 titles fed through the real SwiftTerm parser reach `session.title` sanitized and capped.
@MainActor
struct TerminalTitleSequenceTests {
    private static let escape: UInt8 = 0x1B
    private static let bell: UInt8 = 0x07

    private func makeSession() throws -> SwiftTermSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: TerminalTestSupport.systemShell()
        )
        return TerminalTestSupport.makeSession(configuration)
    }

    private func feedTitle(_ session: SwiftTermSession, _ body: [UInt8]) {
        let bytes = [Self.escape, UInt8(ascii: "]")] + Array("2;".utf8) + body + [Self.bell]
        session.terminalView.feed(byteArray: bytes[...])
    }

    /// TAB, DEL, C1 CSI (U+009B as UTF-8) and a right-to-left override inside the OSC payload.
    private static let hostileBody = Array("safe\t".utf8) + [0x7F] + Array("\u{9B}31m\u{202E}name".utf8)

    /// Positive control: without the proxy, SwiftTerm's parser hands DEL, C1 and the bidi override to the delegate,
    /// so the sanitizer (not the parser) is what removes them in the test below.
    @Test func parserDeliversControlCharactersToTheDelegate() throws {
        let session = try makeSession()
        let raw = SpyTerminalDelegate()
        session.terminalView.terminalDelegate = raw
        feedTitle(session, Self.hostileBody)
        let title = try #require(raw.titles.last)
        #expect(title.unicodeScalars.contains("\u{7F}"))
        #expect(title.unicodeScalars.contains("\u{9B}"))
        #expect(title.unicodeScalars.contains("\u{202E}"))
        session.terminalView.terminalDelegate = session.delegateProxy
    }

    @Test func controlAndBidiCharactersAreStrippedFromTheTitle() throws {
        let session = try makeSession()
        feedTitle(session, Self.hostileBody)
        #expect(session.title == "safe31mname")
    }

    @Test func overLongTitleIsCapped() throws {
        let session = try makeSession()
        let long = String(repeating: "x", count: TerminalKitLimits.maxTitleLength * 2)
        feedTitle(session, Array(long.utf8))
        #expect(session.title == String(repeating: "x", count: TerminalKitLimits.maxTitleLength))
    }

    @Test func titleOfOnlyControlCharactersKeepsTheCurrentTitle() throws {
        let session = try makeSession()
        feedTitle(session, Array("before".utf8))
        #expect(session.title == "before") // Positive control: the parser delivers OSC 2.
        feedTitle(session, [0x09, 0x7F] + Array("\u{9B}\u{202E}\u{2066}".utf8))
        #expect(session.title == "before")
    }
}
