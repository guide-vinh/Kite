@testable import EditorKit
import Testing

struct MarkdownTokenizerTests {
    private func tokens(_ line: String, from state: LineState = .normal) -> SyntaxLineResult {
        SyntaxLanguage.markdown.tokenizer.tokenize(line: line, startState: state)
    }

    @Test func headingIsKeyword() {
        let line = "## Phase 1 🪁"
        #expect(tokens(line).tokens == [SyntaxToken(range: 0 ..< line.utf16.count, role: .keyword)])
        #expect(tokens("#hashtag").tokens.isEmpty)
    }

    @Test func blockQuoteIsComment() {
        #expect(tokens("> quoted").tokens == [SyntaxToken(range: 0 ..< 8, role: .comment)])
    }

    @Test func orderedListNumberAndInlineSpans() {
        let line = "12. Use `make test` and **bold** or *em*, see [docs](a b.md) <!-- note -->"
        let result = tokens(line)
        #expect(TokenAssertions.has(result, "12", .number, in: line))
        #expect(TokenAssertions.has(result, ".", .punctuation, in: line))
        #expect(TokenAssertions.has(result, "`make test`", .string, in: line))
        #expect(TokenAssertions.has(result, "**bold**", .type, in: line))
        #expect(TokenAssertions.has(result, "*em*", .type, in: line))
        #expect(TokenAssertions.has(result, "docs", .function, in: line))
        #expect(TokenAssertions.has(result, "a b.md", .string, in: line))
        #expect(TokenAssertions.has(result, "<!-- note -->", .comment, in: line))
        TokenAssertions.expectWellFormed(result, line: line)
    }

    @Test func bulletAndSnakeCaseStaysPlain() {
        let line = "- call snake_case_name now"
        let result = tokens(line)
        #expect(result.tokens == [SyntaxToken(range: 0 ..< 1, role: .punctuation)])
    }

    @Test func fencedCodeBlockSpansLines() {
        let lines = ["```swift", "# not a heading", "``` not a close", "```"]
        let results = TokenAssertions.tokenize(lines, language: .markdown)
        #expect(results[0].tokens == [
            SyntaxToken(range: 0 ..< 3, role: .punctuation),
            SyntaxToken(range: 3 ..< 8, role: .keyword),
        ])
        #expect(results[0].endState == .fencedCode(fence: "```"))
        #expect(results[1].tokens == [SyntaxToken(range: 0 ..< 15, role: .string)])
        #expect(results[2].endState == .fencedCode(fence: "```"))
        #expect(results[3].tokens == [SyntaxToken(range: 0 ..< 3, role: .punctuation)])
        #expect(results[3].endState == .normal)
    }

    @Test func tildeFenceNeedsTildeToClose() {
        let results = TokenAssertions.tokenize(["~~~~", "```", "~~~~~"], language: .markdown)
        #expect(results[1].endState == .fencedCode(fence: "~~~~"))
        #expect(results[2].endState == .normal)
    }

    @Test func unclosedMarkersStayPlain() {
        let line = "a `b and **c and [d"
        #expect(tokens(line).tokens.isEmpty)
    }
}
