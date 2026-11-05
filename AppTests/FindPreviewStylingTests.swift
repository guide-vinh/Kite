import EditorKit
@testable import Kite
import Testing

/// Runs of one look in a Find in Files preview line: cut at token and match boundaries, tabs expanded.
struct FindPreviewStylingTests {
    @Test func runsAreCutAtTokenAndMatchBoundaries() {
        // "let viewModel = 1": keyword 0..<3, number 16..<17; match "viewModel" 4..<13.
        let segments = FindPreviewStyling.segments(
            of: "let viewModel = 1",
            tokens: [SyntaxToken(range: 0 ..< 3, role: .keyword), SyntaxToken(range: 16 ..< 17, role: .number)],
            matches: [4 ..< 13],
            tabWidth: 4
        )
        #expect(segments == [
            FindPreviewSegment(text: "let", role: .keyword, isMatch: false),
            FindPreviewSegment(text: " ", role: nil, isMatch: false),
            FindPreviewSegment(text: "viewModel", role: nil, isMatch: true),
            FindPreviewSegment(text: " = ", role: nil, isMatch: false),
            FindPreviewSegment(text: "1", role: .number, isMatch: false),
        ])
    }

    @Test func aMatchInsideATokenKeepsTheTokenColour() {
        let segments = FindPreviewStyling.segments(
            of: "\"abc\"", tokens: [SyntaxToken(range: 0 ..< 5, role: .string)], matches: [1 ..< 4], tabWidth: 4
        )
        #expect(segments.map(\.text) == ["\"", "abc", "\""])
        #expect(segments.map(\.role) == [.string, .string, .string])
        #expect(segments.map(\.isMatch) == [false, true, false])
    }

    @Test func tabsExpandToTheTabWidth() {
        let segments = FindPreviewStyling.segments(of: "\tx", tokens: [], matches: [], tabWidth: 2)
        #expect(segments == [FindPreviewSegment(text: "  x", role: nil, isMatch: false)])
    }

    @Test func rangesPastTheLineAreClampedAndEmptyLinesHaveNoRuns() {
        let segments = FindPreviewStyling.segments(of: "ab", tokens: [], matches: [1 ..< 9], tabWidth: 4)
        #expect(segments.map(\.text) == ["a", "b"])
        #expect(segments.map(\.isMatch) == [false, true])
        #expect(FindPreviewStyling.segments(of: "", tokens: [], matches: [0 ..< 3], tabWidth: 4).isEmpty)
    }

    /// UTF-16 offsets: an emoji (two code units) before the match keeps the match on the right characters.
    @Test func offsetsAreUTF16() {
        let segments = FindPreviewStyling.segments(of: "😀 ab", tokens: [], matches: [3 ..< 5], tabWidth: 4)
        #expect(segments.map(\.text) == ["😀 ", "ab"])
        #expect(segments.map(\.isMatch) == [false, true])
    }
}
