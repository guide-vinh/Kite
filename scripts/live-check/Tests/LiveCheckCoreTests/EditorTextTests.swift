import Foundation
import LiveCheckCore
import Testing

struct EditorTextTests {
    let sample = FixtureContents.sampleSwift

    @Test func changeFindsAnAutoClosedBracket() {
        let before = "a\n\nb"
        let change = EditorTextChange.between(before, "a\nfoo()\nb")
        #expect(change == EditorTextChange(offset: 2, removed: "", inserted: "foo()"))
        #expect(EditorTextChange.between(before, before) == nil)
    }

    @Test func changeFindsAnUnclosedBracketInsideAString() {
        let before = "let label = \"value (in a string)\""
        let after = "let label = \"value (in a string()\""
        // The shortest edit is the one inserted "(" before the closing ")" — a closed pair would insert "()".
        #expect(EditorTextChange.between(before, after)?.inserted == "(")
        let closed = "let label = \"value (in a string())\""
        #expect(EditorTextChange.between(before, closed)?.inserted == "()")
    }

    @Test func changeCountsUTF16AndReportsRemovals() {
        let change = EditorTextChange.between("ü value", "ü VAL")
        #expect(change == EditorTextChange(offset: 2, removed: "value", inserted: "VAL"))
    }

    @Test func lineRangesOfTheSampleFile() throws {
        let lines = EditorTextLines.lines(sample)
        #expect(lines.count == 11)
        let second = try #require(EditorTextLines.range(ofLine: 1, in: sample))
        #expect(second == NSRange(location: 16, length: "    let value = 1".utf16.count))
        #expect(EditorTextLines.range(ofLine: 11, in: sample) == nil)
        #expect(EditorTextLines.firstBlankLine(in: sample) == 3)
        #expect(EditorTextLines.line(containing: "func describe", in: sample) == 4)
        #expect(EditorTextLines.line(containing: "let hidden", in: sample) == 5)
    }

    @Test func offsetsAndOccurrences() {
        #expect(EditorTextLines.offset(of: "value", in: sample) == 24)
        let afterFirst = EditorTextLines.offset(of: "value", in: sample, from: 25)
        #expect(afterFirst.map { $0 > 24 } == true)
        #expect(EditorTextLines.offset(of: "absent", in: sample) == nil)
        #expect(EditorTextLines.offset(of: "", in: sample) == nil)
        #expect(EditorTextLines.occurrences(of: "value", in: sample) == 5)
        #expect(EditorTextLines.occurrences(of: "", in: sample) == 0)
    }

    @Test func lineStartsAndPrefixes() {
        let text = "one\ntwo\nthree"
        #expect(EditorTextLines.lineStarts([0, 1, 2], in: text) == [0, 4, 8])
        let typed = "abcone\nabctwo\nabcthree"
        #expect(EditorTextLines.linesBegin([0, 1, 2], with: "abc", in: typed))
        #expect(!EditorTextLines.linesBegin([0, 1, 2], with: "abc", in: "abcone\ntwo\nabcthree"))
        #expect(!EditorTextLines.linesBegin([5], with: "abc", in: typed))
    }

    @Test func saveCleanupOfSwiftAndMarkdown() {
        let swiftSaved = "struct Sample {\n    let value = 1\n}\n"
        #expect(EditorSaveCleanup.lineIsTrimmed(swiftSaved, line: 1))
        #expect(EditorSaveCleanup.endsWithNewline(swiftSaved))
        #expect(EditorSaveCleanup.bodyMatches(swiftSaved, expectedBody: "struct Sample {\n    let value = 1\n}"))
        let untrimmed = "struct Sample {\n    let value = 1   \n}"
        #expect(!EditorSaveCleanup.lineIsTrimmed(untrimmed, line: 1))
        #expect(!EditorSaveCleanup.endsWithNewline(untrimmed))
        #expect(!EditorSaveCleanup.lineIsTrimmed(untrimmed, line: 7))
        let markdown = "# Notes\n\nA line.   \n"
        #expect(EditorSaveCleanup.lineKeepsSpaces(markdown, line: 2, spaces: 3))
        #expect(!EditorSaveCleanup.lineKeepsSpaces("# Notes\n\nA line.\n", line: 2, spaces: 3))
        #expect(!EditorSaveCleanup.lineKeepsSpaces(markdown, line: 2, spaces: 0))
    }
}
