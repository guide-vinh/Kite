@testable import EditorKit
import Foundation
import Testing

/// 1-based line / column (in characters) to UTF-16 ranges, clamped.
@MainActor
struct TextPositionTests {
    private func range(_ text: String, line: Int, column: Int, length: Int = 0) -> NSRange {
        EditorBuffer(text: text).range(line: line, column: column, length: length)
    }

    @Test func firstLineFirstColumnIsTheStart() {
        #expect(range("abc\ndef", line: 1, column: 1) == NSRange(location: 0, length: 0))
    }

    @Test func lineAndColumnWithALength() {
        #expect(range("abc\ndefgh\n", line: 2, column: 2, length: 3) == NSRange(location: 5, length: 3))
    }

    @Test func lastLineWithoutATrailingNewline() {
        #expect(range("a\nb\nlast", line: 3, column: 3, length: 2) == NSRange(location: 6, length: 2))
    }

    @Test func emptyLastLineAfterATrailingNewline() {
        #expect(range("a\nb\n", line: 3, column: 1) == NSRange(location: 4, length: 0))
    }

    @Test(arguments: [0, -3])
    func lineBeforeTheFirstIsTheFirst(line: Int) {
        #expect(range("abc\ndef", line: line, column: 2) == NSRange(location: 1, length: 0))
    }

    @Test func lineAfterTheLastIsTheLast() {
        #expect(range("abc\ndef", line: 99, column: 2) == NSRange(location: 5, length: 0))
    }

    @Test func columnPastTheLineEndIsTheLineEnd() {
        #expect(range("abc\ndef", line: 1, column: 50, length: 4) == NSRange(location: 3, length: 0))
    }

    @Test func columnBeforeTheFirstIsTheFirst() {
        #expect(range("abc\ndef", line: 2, column: 0) == NSRange(location: 4, length: 0))
    }

    @Test func lengthStopsAtTheLineEnd() {
        #expect(range("abc\ndef", line: 1, column: 2, length: 10) == NSRange(location: 1, length: 2))
    }

    /// "é" as e + combining accent (2 UTF-16 units) and a skin-toned emoji (4 units) are one column each.
    @Test func nonASCIICharactersCountAsOneColumnEach() {
        let text = "x\nae\u{301}👍🏽b = 1"
        let found = range(text, line: 2, column: 4, length: 1)
        #expect(found == NSRange(location: 2 + 1 + 2 + 4, length: 1))
        #expect((text as NSString).substring(with: found) == "b")
        let emoji = range(text, line: 2, column: 3, length: 1)
        #expect((text as NSString).substring(with: emoji) == "👍🏽")
    }
}
