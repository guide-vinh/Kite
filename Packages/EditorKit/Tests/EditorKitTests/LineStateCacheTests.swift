@testable import EditorKit
import Testing

struct LineStateCacheTests {
    static let lineCount = 1000

    /// A Swift document of `lineCount` simple lines.
    private func makeDocument() -> [String] {
        (0 ..< Self.lineCount).map { "let value\($0) = \($0) // line" }
    }

    private func makeCache(_ lines: [String]) -> LineStateCache {
        var cache = LineStateCache(tokenizer: SyntaxLanguage.swift.tokenizer, lineCount: lines.count)
        let range = cache.relex(from: 0) { lines[$0] }
        #expect(range == 0 ..< lines.count)
        return cache
    }

    @Test func initialRelexLexesEveryLine() {
        let lines = makeDocument()
        let cache = makeCache(lines)
        #expect(cache.lineCount == Self.lineCount)
        #expect(cache.endState(ofLine: Self.lineCount - 1) == .normal)
    }

    @Test func oneLineEditStopsWhenStatesConverge() {
        var lines = makeDocument()
        var cache = makeCache(lines)
        lines[500] = "let edited = \"text\""
        cache.replaceLines(in: 500 ..< 501, with: 1)
        var visited: [Int] = []
        let range = cache.relex(from: 500, lines: { lines[$0] }, visit: { index, _ in visited.append(index) })
        #expect(range == 500 ..< 502)
        #expect(visited == [500, 501])
    }

    @Test func openingABlockCommentPropagatesToTheEnd() {
        var lines = makeDocument()
        var cache = makeCache(lines)
        lines[10] = "/* opened"
        cache.replaceLines(in: 10 ..< 11, with: 1)
        let range = cache.relex(from: 10) { lines[$0] }
        #expect(range == 10 ..< Self.lineCount)
        #expect(cache.endState(ofLine: Self.lineCount - 1) == .blockComment(depth: 1))
    }

    @Test func openingABlockCommentStopsAfterTheClosingLine() {
        var lines = makeDocument()
        lines[20] = "end */"
        var cache = makeCache(lines)
        lines[10] = "/* opened"
        cache.replaceLines(in: 10 ..< 11, with: 1)
        let range = cache.relex(from: 10) { lines[$0] }
        #expect(range == 10 ..< 21)
        #expect(cache.startState(ofLine: 15) == .blockComment(depth: 1))
        #expect(cache.endState(ofLine: 20) == .normal)
    }

    @Test func closingTheCommentAgainShrinksBack() {
        var lines = makeDocument()
        var cache = makeCache(lines)
        lines[10] = "/* opened"
        cache.replaceLines(in: 10 ..< 11, with: 1)
        cache.relex(from: 10) { lines[$0] }
        lines[10] = "/* opened */"
        cache.replaceLines(in: 10 ..< 11, with: 1)
        let range = cache.relex(from: 10) { lines[$0] }
        #expect(range == 10 ..< Self.lineCount)
        #expect(cache.endState(ofLine: Self.lineCount - 1) == .normal)
    }

    @Test func insertingAndDeletingLinesKeepsStatesAligned() {
        var lines = makeDocument()
        var cache = makeCache(lines)
        lines.insert(contentsOf: ["let a = 1", "let b = 2", "let c = 3"], at: 100)
        cache.replaceLines(in: 100 ..< 100, with: 3)
        #expect(cache.lineCount == Self.lineCount + 3)
        #expect(cache.relex(from: 100) { lines[$0] } == 100 ..< 104)
        lines.removeSubrange(200 ..< 210)
        cache.replaceLines(in: 199 ..< 210, with: 1)
        #expect(cache.lineCount == Self.lineCount - 7)
        #expect(cache.relex(from: 199) { lines[$0] } == 199 ..< 201)
    }

    @Test func relexBacksUpToAnEarlierUnknownLine() {
        let lines = makeDocument()
        var cache = makeCache(lines)
        cache.replaceLines(in: 50 ..< 51, with: 1)
        let range = cache.relex(from: 51) { lines[$0] }
        #expect(range.lowerBound == 50)
    }

    @Test func outOfRangeInputIsClamped() {
        let lines = makeDocument()
        var cache = makeCache(lines)
        cache.replaceLines(in: (Self.lineCount + 5) ..< (Self.lineCount + 9), with: 0)
        #expect(cache.lineCount == Self.lineCount)
        #expect(cache.relex(from: Self.lineCount + 10) { lines[$0] } == Self.lineCount ..< Self.lineCount)
        #expect(cache.endState(ofLine: -1) == nil)
        #expect(cache.startState(ofLine: 0) == .normal)
    }
}
