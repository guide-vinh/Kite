import TerminalCore
@testable import TerminalKit
import Testing

/// The pure accessibility adapter (brief T15 Scope 1, spec TE-A11Y-01/02) over rows the real emulator wrote.
struct TerminalAccessibilityTextTests {
    @Test func asciiRowsJoinWithNewlinesAndLinesOwnTheirNewline() {
        let text = AccessibilityRows.text("hello\r\nworld")
        #expect(text.string == "hello\nworld\n\n")
        #expect(text.length == 13)
        #expect(text.lines.count == 4)
        #expect(text.range(forLine: 0) == 0 ..< 6)
        #expect(text.range(forLine: 1) == 6 ..< 12)
        #expect(text.range(forLine: 2) == 12 ..< 13)
        #expect(text.range(forLine: 3) == 13 ..< 13)
        #expect(text.range(forLine: 4) == nil)
        #expect(text.line(forCharacterIndex: 5) == 0, "the newline belongs to its line")
        #expect(text.line(forCharacterIndex: 6) == 1)
        #expect(text.line(forCharacterIndex: 13) == 3, "the end of the text belongs to the last line")
        #expect(text.line(forCharacterIndex: 99) == 3, "clamped")
        #expect(text.substring(6 ..< 11) == "world")
        #expect(text.substring(10 ..< 14) == nil)
    }

    @Test func trailingBlanksAreTrimmedButInnerBlanksKept() {
        let text = AccessibilityRows.text("ab   \r\n  c  \r\n    ")
        #expect(text.string == "ab\n  c\n\n")
        #expect(text.lines[1].endColumn == 3)
        #expect(text.lines[2].segments.isEmpty)
    }

    @Test func wideCharactersSkipTheirTail() throws {
        let text = AccessibilityRows.text("a中b")
        #expect(text.string == "a中b\n\n\n")
        let line = text.lines[0]
        #expect(line.segments.map(\.column) == [0, 1, 3])
        #expect(line.segments.map(\.endColumn) == [1, 3, 4])
        #expect(text.characterIndex(row: 0, column: 2) == 1, "the tail gives its head")
        #expect(text.characterRange(row: 0, column: 2) == 1 ..< 2)
        #expect(text.position(forCharacterIndex: 2) == TerminalCursorPosition(row: 0, column: 3))
        #expect(line.boundaryIndex(beforeColumn: 2) == 2, "a boundary inside the wide character ends after it")
        let spans = text.cellSpans(for: 1 ..< 2)
        #expect(spans.count == 1)
        #expect(try #require(spans.first).columns == 1 ..< 3)
    }

    @Test func decomposedVietnameseKeepsEachClusterWhole() {
        let nfd = "Vie\u{0302}\u{0323}t"
        let text = AccessibilityRows.text(nfd)
        #expect(Array(text.lines[0].segments.map(\.length)) == [1, 1, 3, 1])
        #expect(text.lines[0].segments.map(\.column) == [0, 1, 2, 3])
        #expect(Array(text.string.unicodeScalars.prefix(6)) == Array(nfd.unicodeScalars))
        #expect(text.characterRange(row: 0, column: 2) == 2 ..< 5)
        #expect(text.substring(2 ..< 5) == "e\u{0302}\u{0323}")
        #expect(text.position(forCharacterIndex: 3) == TerminalCursorPosition(row: 0, column: 2), "inside a cluster")
    }

    @Test func emojiZWJSequenceIsOneCharacter() throws {
        let family = "👩\u{200D}💻"
        let text = AccessibilityRows.text(family + "x")
        let segments = text.lines[0].segments
        #expect(segments.count == 2)
        let first = try #require(segments.first)
        #expect(first.length == family.utf16.count)
        #expect(first.endColumn == 2, "a wide emoji covers two columns")
        #expect(text.substring(0 ..< first.length) == family)
        #expect(text.characterIndex(row: 0, column: 2) == family.utf16.count)
    }

    @Test func emptyRowsAndNoRows() {
        let text = AccessibilityRows.text("")
        #expect(text.string == "\n\n\n")
        #expect(text.range(forLine: 1) == 1 ..< 2)
        #expect(text.position(forCharacterIndex: 1) == TerminalCursorPosition(row: 1, column: 0))
        let none = TerminalAccessibilityText(rows: [], cursor: TerminalCursorPosition(row: 0, column: 0))
        #expect(none.string.isEmpty)
        #expect(none.line(forCharacterIndex: 0) == 0)
        #expect(none.range(forLine: 0) == nil)
        #expect(none.position(forCharacterIndex: 0) == nil)
        #expect(none.insertionPoint == nil)
        #expect(none.cellSpans(for: 0 ..< 0).isEmpty)
    }

    @Test func cursorIsTheInsertionPointClampedToItsLineEnd() {
        let rows = AccessibilityRows.rows("hello\r\na中b")
        let at = { (row: Int, column: Int) in
            TerminalAccessibilityText(rows: rows, cursor: TerminalCursorPosition(row: row, column: column))
                .insertionPoint
        }
        #expect(at(0, 2) == 2)
        #expect(at(0, 10) == 5, "right of the text: the line's end")
        #expect(at(1, 2) == 7, "on a wide tail: its head")
        #expect(at(1, 3) == 8)
        #expect(at(2, 4) == 10, "an empty row: its start")
        #expect(at(9, 0) == nil, "a row outside the text")
        #expect(TerminalAccessibilityText(rows: rows, cursor: nil).insertionPoint == nil, "hidden")
    }

    @Test(arguments: ["hello\r\nworld  x", "a中b\r\n\r\nVie\u{0302}\u{0323}t 👩\u{200D}💻!"])
    func lineAndRangeRoundTrip(fed: String) {
        let text = AccessibilityRows.text(fed)
        for line in text.lines.indices {
            let range = text.range(forLine: line) ?? 0 ..< 0
            for index in range {
                #expect(text.line(forCharacterIndex: index) == line)
            }
            for segment in text.lines[line].segments {
                let index = text.characterIndex(row: line, column: segment.column)
                #expect(index == text.lines[line].start + segment.offset)
                #expect(text.position(forCharacterIndex: index) == TerminalCursorPosition(
                    row: line, column: segment.column
                ))
                #expect(text.characterRange(row: line, column: segment.endColumn - 1).count == segment.length)
            }
        }
        #expect(text.line(forCharacterIndex: text.length) == text.lines.count - 1)
    }

    @Test func cellSpansCoverEachRowOfARange() {
        let text = AccessibilityRows.text("hello\r\nab\r\nxyz")
        // "llo\nab\nx": from row 0 column 2 to row 2 column 1.
        let spans = text.cellSpans(for: 2 ..< 10)
        #expect(spans.map(\.row) == [0, 1, 2])
        #expect(spans.map(\.columns) == [2 ..< 5, 0 ..< 2, 0 ..< 1])
        let caret = text.cellSpans(for: 7 ..< 7)
        #expect(caret.map(\.row) == [1])
        #expect(caret.map(\.columns) == [1 ..< 1])
        let newlineOnly = text.cellSpans(for: 5 ..< 6)
        #expect(newlineOnly.map(\.columns) == [5 ..< 5])
    }
}
