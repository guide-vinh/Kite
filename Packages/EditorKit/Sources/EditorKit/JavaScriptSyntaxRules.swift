/// JavaScript (also JSX, `.mjs`, `.cjs`): template literals span lines; `@decorator` is a function.
enum JavaScriptSyntaxRules {
    static let keywords = [
        "as", "async", "await", "break", "case", "catch", "class", "const", "continue", "debugger", "default",
        "delete", "do", "else", "export", "extends", "false", "finally", "for", "from", "function", "get", "if",
        "import", "in", "instanceof", "let", "new", "null", "of", "return", "set", "static", "super", "switch",
        "this", "throw", "true", "try", "typeof", "undefined", "var", "void", "while", "with", "yield",
    ]

    static let strings = [
        StringDelimiter("`", multiLine: true),
        StringDelimiter("\""),
        StringDelimiter("'"),
    ]

    static let rules = make(keywords: keywords)

    /// Shared with TypeScript, which only adds keywords.
    static func make(keywords: [String]) -> CodeLanguageRules {
        CodeLanguageRules(
            keywords: keywords,
            lineComments: ["//"],
            blockComment: (open: "/*", close: "*/"),
            strings: strings,
            attributePrefixes: "@",
            attributeRole: .function,
            extraIdentifierUnits: "$"
        )
    }
}
