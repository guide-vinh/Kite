@testable import EditorKit
import Testing

struct DiffWordEmphasisTests {
    @Test func marksTheChangedWordOnly() {
        let spans = DiffWordEmphasis.spans(old: "count += 1", new: "count += word.count")
        #expect(spans.old == [9 ..< 10])
        #expect(spans.new == [9 ..< 19])
    }

    @Test func anInsertionLeavesTheOldSideEmpty() {
        let spans = DiffWordEmphasis.spans(old: "String(word)", new: "String(word.trim)")
        #expect(spans.old.isEmpty)
        #expect(spans.new == [11 ..< 16])
    }

    @Test func identicalLinesHaveNoSpans() {
        #expect(DiffWordEmphasis.spans(old: "same", new: "same") == .none)
    }

    @Test func unrelatedLinesHaveNoSpans() {
        #expect(DiffWordEmphasis.spans(old: "alpha beta gamma", new: "12345 67890") == .none)
    }

    @Test func offsetsAreUTF16() {
        let spans = DiffWordEmphasis.spans(old: "😀 a b c d", new: "😀 a b c e")
        #expect(spans.old == [9 ..< 10])
    }

    @Test func tooManyPiecesMarkTheMiddleAsOneSpan() {
        let old = "start " + (0 ..< 800).map { "a\($0)" }.joined(separator: " ") + " end"
        let new = "start " + (0 ..< 800).map { "b\($0)" }.joined(separator: " ") + " end"
        let spans = DiffWordEmphasis.spans(old: old + old, new: new + old)
        #expect(spans.new.count <= 1)
    }

    @Test func piecesSplitWordsSpacesAndPunctuation() {
        let pieces = DiffWordEmphasis.pieces(of: "a_b  c.d").map { String($0.text) }
        #expect(pieces == ["a_b", "  ", "c", ".", "d"])
    }
}
