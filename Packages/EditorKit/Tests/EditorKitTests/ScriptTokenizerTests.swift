@testable import EditorKit
import Testing

/// JavaScript, TypeScript, Python and shell.
struct ScriptTokenizerTests {
    private func tokens(_ line: String, _ language: SyntaxLanguage) -> SyntaxLineResult {
        language.tokenizer.tokenize(line: line, startState: .normal)
    }

    @Test func javaScriptBasics() {
        let line = "const $el = fetch('a\\'b', 42); // go"
        let result = tokens(line, .javaScript)
        #expect(result.tokens == [
            SyntaxToken(range: 0 ..< 5, role: .keyword),
            SyntaxToken(range: 10 ..< 11, role: .punctuation),
            SyntaxToken(range: 12 ..< 17, role: .function),
            SyntaxToken(range: 17 ..< 18, role: .punctuation),
            SyntaxToken(range: 18 ..< 24, role: .string),
            SyntaxToken(range: 24 ..< 25, role: .punctuation),
            SyntaxToken(range: 26 ..< 28, role: .number),
            SyntaxToken(range: 28 ..< 30, role: .punctuation),
            SyntaxToken(range: 31 ..< 36, role: .comment),
        ])
    }

    @Test func templateLiteralSpansLines() {
        let lines = ["const t = `line one", "${x} two`; let y = 1"]
        let results = TokenAssertions.tokenize(lines, language: .javaScript)
        #expect(results[0].endState == .multiLineString(terminator: "`", allowsEscapes: true))
        #expect(results[1].tokens.first == SyntaxToken(range: 0 ..< 9, role: .string))
        #expect(TokenAssertions.has(results[1], "let", .keyword, in: lines[1]))
        #expect(results[1].endState == .normal)
    }

    @Test func javaScriptBlockCommentSpansLines() {
        let results = TokenAssertions.tokenize(["/** doc", " * more */ x"], language: .javaScript)
        #expect(results[0].endState == .blockComment(depth: 1))
        #expect(results[1].tokens == [SyntaxToken(range: 0 ..< 10, role: .comment)])
        #expect(results[1].endState == .normal)
    }

    @Test func typeScriptKeywordsAndTypes() {
        let line = "interface Props { name: string; count: number } // x"
        let result = tokens(line, .typeScript)
        #expect(TokenAssertions.has(result, "interface", .keyword, in: line))
        #expect(TokenAssertions.has(result, "Props", .type, in: line))
        #expect(TokenAssertions.has(result, "string", .keyword, in: line))
        #expect(TokenAssertions.has(result, "// x", .comment, in: line))
        let numbers = tokens("let n: number = 3.25 + \"s\"", .typeScript)
        #expect(TokenAssertions.texts(numbers, role: .number, in: "let n: number = 3.25 + \"s\"") == ["3.25"])
        #expect(TokenAssertions.texts(numbers, role: .string, in: "let n: number = 3.25 + \"s\"") == ["\"s\""])
        // `interface` is only a keyword in TypeScript.
        #expect(!TokenAssertions.has(tokens(line, .javaScript), "interface", .keyword, in: line))
    }

    @Test func pythonBasics() {
        let line = "def greet(name): return f\"hi {name}\" if True else 0b101  # note"
        let result = tokens(line, .python)
        #expect(TokenAssertions.has(result, "def", .keyword, in: line))
        #expect(TokenAssertions.has(result, "greet", .function, in: line))
        #expect(TokenAssertions.has(result, "f\"hi {name}\"", .string, in: line))
        #expect(TokenAssertions.has(result, "True", .keyword, in: line))
        #expect(TokenAssertions.has(result, "0b101", .number, in: line))
        #expect(TokenAssertions.has(result, "# note", .comment, in: line))
    }

    @Test func pythonTripleQuotedStringSpansLines() {
        let lines = ["x = '''start", "middle \" ' ", "end''' + 1"]
        let results = TokenAssertions.tokenize(lines, language: .python)
        #expect(results[0].endState == .multiLineString(terminator: "'''", allowsEscapes: true))
        #expect(results[1].endState == results[0].endState)
        #expect(results[2].tokens.first == SyntaxToken(range: 0 ..< 6, role: .string))
        #expect(TokenAssertions.has(results[2], "1", .number, in: lines[2]))
        #expect(results[2].endState == .normal)
    }

    @Test func shellBasics() {
        let line = "if [ -n \"$HOME\" ]; then echo 'a\\' $PATH 42 # c"
        let result = tokens(line, .shell)
        #expect(TokenAssertions.has(result, "if", .keyword, in: line))
        #expect(TokenAssertions.has(result, "\"$HOME\"", .string, in: line))
        #expect(TokenAssertions.has(result, "then", .keyword, in: line))
        #expect(TokenAssertions.has(result, "'a\\'", .string, in: line))
        #expect(TokenAssertions.has(result, "$PATH", .type, in: line))
        #expect(TokenAssertions.has(result, "42", .number, in: line))
        #expect(TokenAssertions.has(result, "# c", .comment, in: line))
    }

    @Test func shellHashInsideWordIsNotAComment() {
        let line = "echo a#b ${#list}"
        let result = tokens(line, .shell)
        #expect(TokenAssertions.texts(result, role: .comment, in: line).isEmpty)
    }
}
