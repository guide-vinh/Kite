@testable import EditorKit
import Foundation
import Testing

struct LineIndexTests {
    /// Applies a replacement to `text` like `NSTextStorage` does and updates `index`; returns the new text.
    private func edit(
        _ text: String,
        index: inout LineIndex,
        replacing range: NSRange,
        with replacement: String
    ) -> (String, LineIndexEdit) {
        let mutable = NSMutableString(string: text)
        mutable.replaceCharacters(in: range, with: replacement)
        let newLength = (replacement as NSString).length
        let change = index.applyEdit(
            editedRange: NSRange(location: range.location, length: newLength),
            changeInLength: newLength - range.length,
            in: mutable
        )
        return (mutable as String, change)
    }

    @Test func emptyDocumentHasOneLine() {
        let index = LineIndex(text: "")
        #expect(index.lineCount == 1)
        #expect(index.contentRange(ofLine: 0) == NSRange(location: 0, length: 0))
        #expect(index.line(containing: 0) == 0)
    }

    @Test func lastLineWithoutLineBreak() {
        let index = LineIndex(text: "ab\ncd")
        #expect(index.lineStarts == [0, 3])
        #expect(index.contentRange(ofLine: 1) == NSRange(location: 3, length: 2))
        #expect(index.line(containing: 2) == 0)
        #expect(index.line(containing: 3) == 1)
        #expect(index.line(containing: 5) == 1)
    }

    @Test func trailingLineBreakAddsEmptyLine() {
        let index = LineIndex(text: "ab\n")
        #expect(index.lineCount == 2)
        #expect(index.contentRange(ofLine: 1) == NSRange(location: 3, length: 0))
    }

    @Test func carriageReturnStaysInsideItsLine() {
        let index = LineIndex(text: "a\r\nb\rc")
        #expect(index.lineStarts == [0, 3])
        #expect(index.contentRange(ofLine: 0) == NSRange(location: 0, length: 2))
    }

    @Test func utf16OffsetsCountEmojiAsTwoUnits() {
        let index = LineIndex(text: "👋\nx")
        #expect(index.lineStarts == [0, 3])
    }

    @Test func insertingLinesInTheMiddle() {
        var index = LineIndex(text: "one\ntwo\nthree")
        let (text, change) = edit(
            "one\ntwo\nthree",
            index: &index,
            replacing: NSRange(location: 5, length: 0),
            with: "X\nY\n"
        )
        #expect(text == "one\ntX\nY\nwo\nthree")
        #expect(change == LineIndexEdit(oldLines: 1 ..< 2, newLineCount: 3))
        #expect(index == LineIndex(text: text as NSString))
    }

    @Test func deletingAcrossLines() {
        var index = LineIndex(text: "one\ntwo\nthree\nfour")
        let (text, change) = edit(
            "one\ntwo\nthree\nfour",
            index: &index,
            replacing: NSRange(location: 2, length: 8),
            with: ""
        )
        #expect(text == "onree\nfour")
        #expect(change == LineIndexEdit(oldLines: 0 ..< 3, newLineCount: 1))
        #expect(index == LineIndex(text: text as NSString))
    }

    @Test func deletingTheOnlyLineBreak() {
        var index = LineIndex(text: "ab\ncd")
        let (text, change) = edit("ab\ncd", index: &index, replacing: NSRange(location: 2, length: 1), with: "")
        #expect(text == "abcd")
        #expect(change == LineIndexEdit(oldLines: 0 ..< 2, newLineCount: 1))
        #expect(index.lineStarts == [0])
        #expect(index.textLength == 4)
    }

    @Test func editAtEndOfLastLine() {
        var index = LineIndex(text: "ab\ncd")
        let (text, change) = edit("ab\ncd", index: &index, replacing: NSRange(location: 5, length: 0), with: "\n")
        #expect(change == LineIndexEdit(oldLines: 1 ..< 2, newLineCount: 2))
        #expect(index == LineIndex(text: text as NSString))
        #expect(index.lineCount == 3)
    }

    @Test func singleCharacterEditTouchesOneLine() {
        var index = LineIndex(text: "a\nb\nc")
        let (_, change) = edit("a\nb\nc", index: &index, replacing: NSRange(location: 2, length: 1), with: "B")
        #expect(change == LineIndexEdit(oldLines: 1 ..< 2, newLineCount: 1))
    }

    @Test func manyEditsMatchARebuiltIndex() {
        var text = "first\nsecond line\n\nfourth 👋\nlast"
        var index = LineIndex(text: text as NSString)
        let edits: [(Int, Int, String)] = [
            (0, 0, "\n"), (3, 4, "x"), (5, 0, "a\nb\nc"), (1, 10, ""), (0, 0, "🙂"), (4, 2, "\n\n"),
        ]
        for (location, length, replacement) in edits {
            let total = (text as NSString).length
            let safeLocation = min(location, total)
            let range = NSRange(location: safeLocation, length: min(length, total - safeLocation))
            (text, _) = edit(text, index: &index, replacing: range, with: replacement)
            #expect(index == LineIndex(text: text as NSString))
        }
    }
}
