import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// `scrollbackText(maxLines:maxBytes:)` (brief 49 Peer 5, FR-TERM-25), fed bytes headless (no shell
/// is started): wrapped lines joined, the newest lines within both limits, the alternate screen excluded, blank lines
/// at the end dropped, wide characters intact. The view starts at 80 columns (no frame yet).
@MainActor
struct ScrollbackExportEngineTests {
    private static let enterAlternate = "\u{1B}[?1049h"
    private static let leaveAlternate = "\u{1B}[?1049l"

    /// An unstarted Kite session (no shell), fed `text` straight into its emulator.
    private static func session(fed text: String) throws -> any TerminalSession {
        // Nothing is started, so the folder is only named, never created or used.
        let directory = FileManager.default.temporaryDirectory
        let configuration = try TerminalTestSupport.isolatedConfiguration(directory: directory, shell: nil)
        let session = KiteSessionTestSupport.makeSession(configuration)
        session.engine.feed(Array(text.utf8))
        return session
    }

    private static func export(_ text: String, maxLines: Int = 100, maxBytes: Int = 100_000)
        async throws -> String
    {
        try await session(fed: text).scrollbackText(maxLines: maxLines, maxBytes: maxBytes)
    }

    @Test
    func wrappedLinesComeBackJoined() async throws {
        let long = String(repeating: "0123456789", count: 10) + "END" // 103 columns: one autowrap.
        let text = try await Self.export("\(long)\r\nnext\r\n")
        #expect(text == "\(long)\nnext")
    }

    @Test
    func limitsKeepTheNewestLines() async throws {
        let lines = (1 ... 300).map { "line \($0)" }
        let fed = lines.joined(separator: "\r\n")
        // All 300 lines need a line limit above them (the helper's default, 100, would keep the newest 100).
        let all = try await Self.export(fed, maxLines: lines.count)
        #expect(all == lines.joined(separator: "\n"))
        let three = try await Self.export(fed, maxLines: 3)
        #expect(three == "line 298\nline 299\nline 300")
        let bytes = try await Self.export(fed, maxBytes: 17)
        #expect(bytes == "line 299\nline 300")
    }

    @Test
    func theAlternateScreenIsExcluded() async throws {
        let fed = "before\r\n$ less file\r\n" + Self.enterAlternate + "FRAME OF A FULL-SCREEN PROGRAM"
        let text = try await Self.export(fed)
        #expect(text.contains("before"))
        #expect(text.contains("$ less file"))
        #expect(!text.contains("FRAME"))
        let after = try await Self.export(fed + Self.leaveAlternate + "$ ")
        #expect(!after.contains("FRAME"))
        #expect(after.hasPrefix("before\n$ less file"))
    }

    @Test
    func blankLinesAtTheEndAreDropped() async throws {
        let text = try await Self.export("one   \r\n\r\ntwo\r\n\r\n\r\n")
        #expect(text == "one\n\ntwo")
        #expect(try await Self.export("").isEmpty)
    }

    @Test
    func wideCharactersStayIntact() async throws {
        let wide = String(repeating: "日本語", count: 14) // 84 columns: the 41st character wraps.
        let text = try await Self.export("\(wide)\r\nTiếng Việt ✓\r\n")
        #expect(text == "\(wide)\nTiếng Việt ✓")
    }

    @Test
    func colorsAndTitlesAreNotPartOfTheText() async throws {
        let text = try await Self.export("\u{1B}[1;31merror:\u{1B}[0m bad\r\n\u{1B}]0;a title\u{07}done")
        #expect(text == "error: bad\ndone")
    }
}
