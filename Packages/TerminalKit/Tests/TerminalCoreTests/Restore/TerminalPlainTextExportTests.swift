import Foundation
@testable import TerminalCore
import Testing

/// The pure export of brief 49 Peer 5 (FR-TERM-25): joining, trimming, limits, and how far `tail` reads.
struct TerminalPlainTextExportTests {
    private static func hard(_ text: String) -> TerminalPlainTextLine {
        TerminalPlainTextLine(text: text, isSoftWrapped: false)
    }

    private static func wrapped(_ text: String) -> TerminalPlainTextLine {
        TerminalPlainTextLine(text: text, isSoftWrapped: true)
    }

    private static func export(_ lines: [TerminalPlainTextLine], maxLines: Int = 100, maxBytes: Int = 10000) -> String {
        let tail = TerminalPlainTextExport.tail(count: lines.count, maxLines: maxLines, maxBytes: maxBytes) {
            lines[$0]
        }
        return TerminalPlainTextExport.text(of: tail, maxLines: maxLines, maxBytes: maxBytes)
    }

    @Test func hardLinesLoseTrailingBlanksWrappedLinesKeepThem() {
        #expect(Self.hard("ls -la   ").text == "ls -la")
        #expect(Self.wrapped("echo a   ").text == "echo a   ")
    }

    @Test func softWrappedRowsJoinIntoOneLogicalLine() {
        let lines = [Self.wrapped("0123456789"), Self.wrapped("abcdefghij"), Self.hard("XYZ  "), Self.hard("next")]
        #expect(Self.export(lines) == "0123456789abcdefghijXYZ\nnext")
    }

    @Test func blankLinesAtTheEndAreDroppedOthersKept() {
        let lines = [Self.hard("one"), Self.hard(""), Self.hard("two"), Self.hard("   "), Self.hard(""), Self.hard("")]
        #expect(Self.export(lines) == "one\n\ntwo")
    }

    @Test func aBufferOfBlanksExportsNothing() {
        #expect(Self.export([Self.hard(""), Self.hard("  ")]).isEmpty)
        #expect(Self.export([]).isEmpty)
        #expect(Self.export([Self.hard("x")], maxLines: 0).isEmpty)
        #expect(Self.export([Self.hard("x")], maxBytes: 0).isEmpty)
    }

    @Test func lineLimitKeepsTheNewestLines() {
        let lines = (1 ... 50).map { Self.hard("line \($0)") }
        let text = Self.export(lines, maxLines: 3)
        #expect(text == "line 48\nline 49\nline 50")
    }

    @Test func lineLimitCountsLogicalLines() {
        let lines = [Self.hard("old"), Self.wrapped("aaaa"), Self.hard("bbbb"), Self.wrapped("cccc"), Self.hard("dd")]
        #expect(Self.export(lines, maxLines: 2) == "aaaabbbb\nccccdd")
    }

    @Test func byteLimitKeepsTheNewestLinesThatFit() {
        let lines = (1 ... 20).map { Self.hard(String(format: "%04d", $0)) } // 4 bytes each, 5 with "\n".
        let text = Self.export(lines, maxBytes: 14)
        #expect(text == "0018\n0019\n0020")
        #expect(text.utf8.count <= 14)
    }

    @Test func byteLimitCountsUTF8Bytes() {
        let lines = [Self.hard("Tiếng"), Self.hard("Việt"), Self.hard("日本語")]
        // "Việt\n日本語" is 6 + 1 + 9 = 16 bytes: one more than the limit.
        let text = Self.export(lines, maxBytes: 15)
        #expect(text == "日本語")
        #expect(Self.export(lines, maxBytes: 16) == "Việt\n日本語")
    }

    @Test func aSingleLineLongerThanTheLimitKeepsItsEndAtACharacterBoundary() {
        let lines = [Self.wrapped("ab日本"), Self.hard("語c")]
        let text = Self.export(lines, maxBytes: 7) // "ab日本語c" is 14 bytes; "本語c" is 7.
        #expect(text == "本語c")
        let emoji = Self.export([Self.hard("x👩‍💻y")], maxBytes: 12)
        #expect(emoji == "👩‍💻y") // The cluster stays whole (11 + 1 bytes).
    }

    @Test func tailStopsReadingOnceItHasEnough() {
        let lines = (1 ... 10000).map { Self.hard("row \($0)") }
        var reads = 0
        let tail = TerminalPlainTextExport.tail(count: lines.count, maxLines: 5, maxBytes: 100_000) { index in
            reads += 1
            return lines[index]
        }
        #expect(reads <= 6)
        #expect(TerminalPlainTextExport.text(of: tail, maxLines: 5, maxBytes: 100_000)
            == "row 9996\nrow 9997\nrow 9998\nrow 9999\nrow 10000")
        var byteReads = 0
        _ = TerminalPlainTextExport.tail(count: lines.count, maxLines: 10000, maxBytes: 50) { index in
            byteReads += 1
            return lines[index]
        }
        #expect(byteReads < 20)
    }

    @Test func tailSkipsTrailingBlankRowsBeforeCounting() {
        let lines = [Self.hard("a"), Self.hard("b"), Self.hard(""), Self.hard(""), Self.hard("")]
        #expect(Self.export(lines, maxLines: 1) == "b")
    }
}
