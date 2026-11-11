/// The brackets and quotes typing auto-closes in a language: `( [ {` everywhere, and the language's string quotes
/// (none that is common in prose: no `'` in plain text or Markdown, where it is an apostrophe).
struct AutoClosePairs: Sendable, Equatable {
    /// Openers and their closers (UTF-16 units; a quote closes itself).
    let pairs: [UInt16: UInt16]

    init(language: SyntaxLanguage) {
        var pairs: [UInt16: UInt16] = [
            CodeUnit.openParen: CodeUnit.closeParen,
            CodeUnit.openBracket: CodeUnit.closeBracket,
            CodeUnit.openBrace: CodeUnit.closeBrace,
        ]
        for quote in Self.quotes(of: language) {
            pairs[quote] = quote
        }
        self.pairs = pairs
    }

    /// The closer of `unit` when it is an opener (a quote is its own closer).
    func closer(of unit: UInt16) -> UInt16? {
        pairs[unit]
    }

    /// Whether `unit` closes some pair (types over an auto-inserted closer).
    func isCloser(_ unit: UInt16) -> Bool {
        pairs.values.contains(unit)
    }

    static func isQuote(_ unit: UInt16) -> Bool {
        unit == CodeUnit.quote || unit == CodeUnit.apostrophe || unit == CodeUnit.backtick
    }

    private static func quotes(of language: SyntaxLanguage) -> [UInt16] {
        switch language {
        case .javaScript, .typeScript, .shell: [CodeUnit.quote, CodeUnit.apostrophe, CodeUnit.backtick]
        case .python, .yaml: [CodeUnit.quote, CodeUnit.apostrophe]
        case .swift, .json, .plainText: [CodeUnit.quote]
        case .markdown: [CodeUnit.quote, CodeUnit.backtick]
        }
    }
}
