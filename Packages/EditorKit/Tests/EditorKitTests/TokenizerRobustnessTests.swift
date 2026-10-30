@testable import EditorKit
import Testing

/// Hostile input must never crash and must produce in-bounds, sorted ranges.
struct TokenizerRobustnessTests {
    static let hostileLines = [
        "",
        "\"",
        "'",
        "`",
        "\"\"\"",
        "/*",
        "*/",
        "\\",
        "#",
        "@",
        "$",
        "0x",
        "1e",
        "1e+",
        "let s = \"unterminated 👋🏽 e\u{301}",
        "👨‍👩‍👧‍👦 = \"🪁\" // 🎉",
        "e\u{301}\u{302}\u{303} café naïve",
        "line with cr\r",
        "\r",
        "a\rb\r\"c",
        "#\"raw unterminated",
        "##\"\"\"",
        "[link](unterminated",
        "**",
        "```",
        "- ",
        "1.",
        "key: 'unterminated",
        "\u{FEFF}bom inside",
        String(repeating: "(\"", count: 200),
        String(repeating: "/*", count: 50) + String(repeating: "*/", count: 49),
    ]

    static let startStates: [LineState] = [
        .normal,
        .blockComment(depth: 3),
        .multiLineString(terminator: "\"\"\"", allowsEscapes: true),
        .multiLineString(terminator: "\"#", allowsEscapes: false),
        .fencedCode(fence: "```"),
    ]

    @Test(arguments: SyntaxLanguage.allCases)
    func hostileLinesProduceWellFormedTokens(language: SyntaxLanguage) {
        let tokenizer = language.tokenizer
        for line in Self.hostileLines {
            for state in Self.startStates {
                let result = tokenizer.tokenize(line: line, startState: state)
                TokenAssertions.expectWellFormed(result, line: line)
            }
        }
    }

    @Test func unterminatedStringWithEmojiCoversTheRestOfTheLine() {
        let line = "x = \"👋🏽 e\u{301}"
        let result = SyntaxLanguage.swift.tokenizer.tokenize(line: line, startState: .normal)
        #expect(result.tokens.last == SyntaxToken(range: 4 ..< line.utf16.count, role: .string))
    }

    @Test func nonASCIIIdentifiersAreSingleWords() {
        let line = "let naïve👋 = 1"
        let result = SyntaxLanguage.swift.tokenizer.tokenize(line: line, startState: .normal)
        #expect(TokenAssertions.has(result, "1", .number, in: line))
        #expect(TokenAssertions.texts(result, role: .number, in: line) == ["1"])
    }
}
