/// Swift: nested block comments, `"""` multi-line and `#"…"#` raw strings, `@attribute` / `#directive` as keyword.
enum SwiftSyntaxRules {
    static let rules = CodeLanguageRules(
        keywords: [
            "actor", "any", "Any", "as", "associatedtype", "async", "await", "borrowing", "break", "case", "catch",
            "class", "consuming", "continue", "convenience", "default", "defer", "deinit", "didSet", "do",
            "dynamic", "else", "enum", "extension", "fallthrough", "false", "fileprivate", "final", "for", "func",
            "get", "guard", "if", "import", "in", "indirect", "init", "inout", "internal", "is", "isolated",
            "lazy", "let", "macro", "mutating", "nil", "nonisolated", "nonmutating", "open", "operator",
            "optional", "override", "package", "precedencegroup", "private", "protocol", "public", "repeat",
            "required", "rethrows", "return", "self", "Self", "sending", "set", "some", "static", "struct",
            "subscript", "super", "switch", "throw", "throws", "true", "try", "typealias", "unowned", "var",
            "weak", "where", "while", "willSet",
        ],
        lineComments: ["//"],
        blockComment: (open: "/*", close: "*/"),
        nestedBlockComments: true,
        strings: [
            StringDelimiter("\"\"\"", multiLine: true),
            StringDelimiter("\""),
        ],
        supportsHashRawStrings: true,
        attributePrefixes: "@#",
        attributeRole: .keyword
    )
}
