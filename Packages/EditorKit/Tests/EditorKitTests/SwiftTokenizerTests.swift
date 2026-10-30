@testable import EditorKit
import Testing

struct SwiftTokenizerTests {
    private func tokens(_ line: String, from state: LineState = .normal) -> SyntaxLineResult {
        SyntaxLanguage.swift.tokenizer.tokenize(line: line, startState: state)
    }

    @Test func keywordsStringsCommentsNumbersAtExactRanges() {
        let line = "let café = \"hi 👋\" + 0x1F_FF // done"
        let result = tokens(line)
        #expect(result.tokens == [
            SyntaxToken(range: 0 ..< 3, role: .keyword),
            SyntaxToken(range: 9 ..< 10, role: .punctuation),
            SyntaxToken(range: 11 ..< 18, role: .string),
            SyntaxToken(range: 19 ..< 20, role: .punctuation),
            SyntaxToken(range: 21 ..< 28, role: .number),
            SyntaxToken(range: 29 ..< 36, role: .comment),
        ])
        #expect(result.endState == .normal)
    }

    @Test func typesFunctionsAttributesAndFloats() {
        let line = "@MainActor func load(url: URL) -> Double { compute(1.5e3, 1..<5) }"
        let result = tokens(line)
        #expect(TokenAssertions.has(result, "@MainActor", .keyword, in: line))
        #expect(TokenAssertions.has(result, "func", .keyword, in: line))
        #expect(TokenAssertions.has(result, "load", .function, in: line))
        #expect(TokenAssertions.has(result, "URL", .type, in: line))
        #expect(TokenAssertions.has(result, "Double", .type, in: line))
        #expect(TokenAssertions.has(result, "compute", .function, in: line))
        #expect(TokenAssertions.has(result, "1.5e3", .number, in: line))
        #expect(TokenAssertions.texts(result, role: .number, in: line) == ["1.5e3", "1", "5"])
    }

    @Test func escapedQuoteStaysInsideString() {
        let line = #"x = "a \"b\" c" + y"#
        let result = tokens(line)
        #expect(TokenAssertions.texts(result, role: .string, in: line) == [#""a \"b\" c""#])
    }

    @Test func rawStringAndDirective() {
        let line = ##"#if DEBUG let s = #"no \escape "here""# #endif"##
        let result = tokens(line)
        #expect(TokenAssertions.has(result, "#if", .keyword, in: line))
        #expect(TokenAssertions.texts(result, role: .string, in: line) == [##"#"no \escape "here""#"##])
        #expect(TokenAssertions.has(result, "#endif", .keyword, in: line))
    }

    @Test func nestedBlockCommentSpansLines() {
        let lines = ["a /* outer /* inner */", "still comment", "end */ let b = 1"]
        let results = TokenAssertions.tokenize(lines, language: .swift)
        #expect(results[0].endState == .blockComment(depth: 1))
        #expect(results[0].tokens.last == SyntaxToken(range: 2 ..< 22, role: .comment))
        #expect(results[1].tokens == [SyntaxToken(range: 0 ..< 13, role: .comment)])
        #expect(results[1].endState == .blockComment(depth: 1))
        #expect(results[2].tokens.first == SyntaxToken(range: 0 ..< 6, role: .comment))
        #expect(TokenAssertions.has(results[2], "let", .keyword, in: lines[2]))
        #expect(results[2].endState == .normal)
    }

    @Test func multiLineStringSpansLines() {
        let lines = ["let s = \"\"\"", "  // not a comment \\\"\"\"", "  \"\"\" + x"]
        let results = TokenAssertions.tokenize(lines, language: .swift)
        #expect(results[0].endState == .multiLineString(terminator: "\"\"\"", allowsEscapes: true))
        #expect(results[1].tokens == [SyntaxToken(range: 0 ..< lines[1].utf16.count, role: .string)])
        #expect(results[1].endState == results[0].endState)
        #expect(results[2].tokens.first == SyntaxToken(range: 0 ..< 5, role: .string))
        #expect(results[2].endState == .normal)
    }

    @Test func unterminatedStringEndsAtLineEnd() {
        let line = "let s = \"never closed"
        let result = tokens(line)
        #expect(result.tokens.last == SyntaxToken(range: 8 ..< line.utf16.count, role: .string))
        #expect(result.endState == .normal)
    }
}
