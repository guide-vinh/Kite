@testable import EditorKit
import Testing

/// JSON and YAML.
struct DataFormatTokenizerTests {
    private func tokens(_ line: String, _ language: SyntaxLanguage) -> SyntaxLineResult {
        language.tokenizer.tokenize(line: line, startState: .normal)
    }

    @Test func jsonKeysValuesLiteralsNumbers() {
        let line = #"{"name": "kite", "n": -1.5e2, "ok": true, "x": null}"#
        let result = tokens(line, .json)
        #expect(TokenAssertions.texts(result, role: .type, in: line) == [#""name""#, #""n""#, #""ok""#, #""x""#])
        #expect(TokenAssertions.texts(result, role: .string, in: line) == [#""kite""#])
        #expect(TokenAssertions.has(result, "-1.5e2", .number, in: line))
        #expect(TokenAssertions.texts(result, role: .keyword, in: line) == ["true", "null"])
        #expect(result.tokens.first == SyntaxToken(range: 0 ..< 1, role: .punctuation))
    }

    @Test func jsonCommentsIncludingBlockAcrossLines() {
        let lines = [#"{ "a": 1, // trailing"#, "/* block", "end */ \"b\": 2"]
        let results = TokenAssertions.tokenize(lines, language: .json)
        #expect(TokenAssertions.has(results[0], "// trailing", .comment, in: lines[0]))
        #expect(results[1].endState == .blockComment(depth: 1))
        #expect(results[2].tokens.first == SyntaxToken(range: 0 ..< 6, role: .comment))
        #expect(TokenAssertions.has(results[2], "\"b\"", .type, in: lines[2]))
        #expect(TokenAssertions.has(results[2], "2", .number, in: lines[2]))
        #expect(results[2].endState == .normal)
    }

    @Test func yamlKeysScalarsComments() {
        let line = "  timeout-minutes: 30 # per job"
        let result = tokens(line, .yaml)
        #expect(result.tokens == [
            SyntaxToken(range: 2 ..< 17, role: .type),
            SyntaxToken(range: 17 ..< 18, role: .punctuation),
            SyntaxToken(range: 19 ..< 21, role: .number),
            SyntaxToken(range: 22 ..< 31, role: .comment),
        ])
    }

    @Test func yamlListsStringsLiteralsAnchors() {
        let line = "- name: \"Build #1\"  # x"
        let result = tokens(line, .yaml)
        #expect(TokenAssertions.has(result, "-", .punctuation, in: line))
        #expect(TokenAssertions.has(result, "name", .type, in: line))
        #expect(TokenAssertions.has(result, "\"Build #1\"", .string, in: line))
        #expect(TokenAssertions.has(result, "# x", .comment, in: line))
        let flags = "enabled: true, base: &defaults"
        let flagTokens = tokens(flags, .yaml)
        #expect(TokenAssertions.has(flagTokens, "true", .keyword, in: flags))
        #expect(TokenAssertions.has(flagTokens, "&defaults", .function, in: flags))
    }

    @Test func yamlPlainScalarWithHashOrColonInsideStaysPlain() {
        let line = "url: http://example.test/a#b"
        let result = tokens(line, .yaml)
        #expect(TokenAssertions.texts(result, role: .comment, in: line).isEmpty)
        #expect(TokenAssertions.texts(result, role: .type, in: line) == ["url"])
    }

    @Test func yamlDocumentMarker() {
        let result = tokens("---", .yaml)
        #expect(result.tokens == [SyntaxToken(range: 0 ..< 3, role: .punctuation)])
    }
}
