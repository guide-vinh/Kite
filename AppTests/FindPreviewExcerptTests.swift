import CoreKit
import EditorKit
@testable import Kite
import Testing

/// The lines the Find in Files preview shows around a match.
struct FindPreviewExcerptTests {
    private static func match(line: Int, text: String, ranges: [Range<Int>] = [0 ..< 1]) -> ContentSearchMatch {
        ContentSearchMatch(relativePath: "a.swift", line: line, column: 1, lineText: text, matchRanges: ranges)
    }

    private static func numbered(_ count: Int) -> [String] {
        (1 ... count).map { "line \($0)" }
    }

    @Test func theRangeIsTheContextAroundTheMatchClampedToTheFile() {
        #expect(FindPreviewExcerpt.lineRange(matchLine: 10, lineCount: 30, context: 4) == 6 ... 14)
        #expect(FindPreviewExcerpt.lineRange(matchLine: 2, lineCount: 30, context: 4) == 1 ... 6)
        #expect(FindPreviewExcerpt.lineRange(matchLine: 29, lineCount: 30, context: 4) == 25 ... 30)
        #expect(FindPreviewExcerpt.lineRange(matchLine: 1, lineCount: 1, context: 4) == 1 ... 1)
        #expect(FindPreviewExcerpt.lineRange(matchLine: 3, lineCount: 30, context: 0) == 3 ... 3)
    }

    @Test func aLineNoLongerInTheFileHasNoRange() {
        #expect(FindPreviewExcerpt.lineRange(matchLine: 31, lineCount: 30, context: 4) == nil)
        #expect(FindPreviewExcerpt.lineRange(matchLine: 0, lineCount: 30, context: 4) == nil)
        let excerpt = FindPreviewExcerpt.make(
            lines: Self.numbered(3), match: Self.match(line: 5, text: "line 5"), context: 2, tokenizer: nil
        )
        #expect(excerpt == nil)
    }

    @Test func theExcerptHoldsTheNumberedLinesAndTheMatchRanges() throws {
        let match = Self.match(line: 5, text: "line 5", ranges: [0 ..< 4])
        let excerpt = try #require(FindPreviewExcerpt.make(
            lines: Self.numbered(9), match: match, context: 2, tokenizer: nil
        ))
        #expect(excerpt.lines.map(\.number) == [3, 4, 5, 6, 7])
        #expect(excerpt.lines.map(\.text) == ["line 3", "line 4", "line 5", "line 6", "line 7"])
        // Outside `#expect`: its macro rejects this key path.
        let isPlain = excerpt.lines.allSatisfy(\.tokens.isEmpty)
        #expect(isPlain)
        #expect(excerpt.matchLine == 5)
        #expect(excerpt.matchRanges == [0 ..< 4])
        #expect(excerpt.relativePath == "a.swift")
    }

    @Test func aChangedMatchLineDropsTheMatchRanges() throws {
        let match = Self.match(line: 2, text: "old text", ranges: [0 ..< 3])
        let excerpt = try #require(FindPreviewExcerpt.make(
            lines: Self.numbered(4), match: match, context: 1, tokenizer: nil
        ))
        #expect(excerpt.matchRanges.isEmpty)
        #expect(excerpt.lines.map(\.number) == [1, 2, 3])
    }

    /// A block comment opened above the excerpt colours its first lines as a comment: lexing starts at the file's top.
    @Test func lexingStartsAtTheFileTopSoOpenCommentsCarryIn() throws {
        let lines = ["/* open", "still comment", "end */", "let x = 1", "let y = 2"]
        let match = Self.match(line: 4, text: "let x = 1")
        let excerpt = try #require(FindPreviewExcerpt.make(
            lines: lines, match: match, context: 2, tokenizer: SyntaxLanguage.swift.tokenizer
        ))
        #expect(excerpt.lines.map(\.number) == [2, 3, 4, 5])
        #expect(excerpt.lines[0].tokens.map(\.role) == [.comment])
        #expect(excerpt.lines[0].tokens.first?.range == 0 ..< "still comment".utf16.count)
        #expect(excerpt.lines[2].tokens.first?.role == .keyword)
    }

    @Test func textSplitsOnLineFeedsAndCRLFs() {
        #expect(FindPreviewExcerpt.lines(of: "a\nb\r\nc") == ["a", "b", "c"])
        #expect(FindPreviewExcerpt.lines(of: "a\n") == ["a", ""])
        #expect(FindPreviewExcerpt.lines(of: "") == [""])
    }
}
