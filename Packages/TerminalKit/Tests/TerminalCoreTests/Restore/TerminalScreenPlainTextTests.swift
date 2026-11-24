@testable import TerminalCore
import Testing

/// The Kite engine's export (brief 49 Peer 5, FR-TERM-25) over fed bytes, headless: wrapped rows joined, the newest
/// lines kept within the limits, the alternate screen never exported, blank rows at the end dropped, wide characters
/// and clusters intact.
struct TerminalScreenPlainTextTests {
    private static let enterAlternate = Array("\u{1B}[?1049h".utf8)
    private static let leaveAlternate = Array("\u{1B}[?1049l".utf8)

    private static func emulator(_ text: String, columns: Int = 10, rows: Int = 4) -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: columns, rows: rows, scrollbackLines: 1000)
        emulator.feed(Array(text.utf8))
        return emulator
    }

    private static func export(_ emulator: TerminalEmulator, maxLines: Int = 100, maxBytes: Int = 10000) -> String {
        emulator.screen.normalBufferPlainText(maxLines: maxLines, maxBytes: maxBytes)
    }

    @Test func autowrappedRowsComeBackAsOneLine() {
        let emulator = Self.emulator("abcdefghijKLMNOPQRSTuv\r\nnext\r\n")
        #expect(Self.export(emulator) == "abcdefghijKLMNOPQRSTuv\nnext")
    }

    @Test func blankRowsBelowTheTextAreDropped() {
        let emulator = Self.emulator("one\r\n\r\ntwo   ", rows: 8)
        #expect(Self.export(emulator) == "one\n\ntwo")
    }

    @Test func scrollbackAndScreenInOrderNewestKept() {
        let text = (1 ... 30).map { "line \($0)" }.joined(separator: "\r\n")
        let emulator = Self.emulator(text, columns: 20, rows: 5)
        #expect(emulator.screen.scrollbackCount == 25)
        #expect(Self.export(emulator) == (1 ... 30).map { "line \($0)" }.joined(separator: "\n"))
        #expect(Self.export(emulator, maxLines: 2) == "line 29\nline 30")
        let bytes = Self.export(emulator, maxBytes: 16)
        #expect(bytes == "line 29\nline 30")
    }

    @Test func theAlternateScreenIsNeverExported() {
        var emulator = Self.emulator("shell output\r\n$ vim\r\n", columns: 20)
        emulator.feed(Self.enterAlternate + Array("FULL SCREEN FRAME".utf8))
        #expect(emulator.screen.isAlternateScreenActive)
        let whileShown = Self.export(emulator)
        #expect(whileShown == "shell output\n$ vim")
        #expect(!whileShown.contains("FULL"))
        emulator.feed(Self.leaveAlternate + Array("$ ".utf8))
        let afterwards = Self.export(emulator)
        #expect(!afterwards.contains("FULL"))
        #expect(afterwards.hasPrefix("shell output\n$ vim"))
    }

    @Test func wideCharactersAndClustersStayWhole() {
        // 日本語 is three wide characters (6 columns); with 7 columns the fourth wraps and pads the row's last cell.
        let emulator = Self.emulator("日本語テスト\r\n👩‍💻 ok\r\nTiếng Việt\r\n", columns: 7, rows: 6)
        #expect(Self.export(emulator) == "日本語テスト\n👩‍💻 ok\nTiếng Việt")
    }

    @Test func sgrAndOtherSequencesLeaveOnlyText() {
        let emulator = Self.emulator("\u{1B}[1;31merror:\u{1B}[0m bad\r\n\u{1B}]0;title\u{07}done", columns: 20)
        #expect(Self.export(emulator) == "error: bad\ndone")
    }
}
