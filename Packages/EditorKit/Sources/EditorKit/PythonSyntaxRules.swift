/// Python: `#` comments, `'''`/`"""` strings span lines, `r`/`b`/`f`/`u` string prefixes, `@decorator` is a function.
enum PythonSyntaxRules {
    private static let prefixes = ["r", "b", "f", "u", "rb", "br", "fr", "rf"]

    static let rules = CodeLanguageRules(
        keywords: [
            "False", "None", "True", "and", "as", "assert", "async", "await", "break", "case", "class", "cls",
            "continue", "def", "del", "elif", "else", "except", "finally", "for", "from", "global", "if",
            "import", "in", "is", "lambda", "match", "nonlocal", "not", "or", "pass", "raise", "return", "self",
            "try", "while", "with", "yield",
        ],
        lineComments: ["#"],
        strings: [
            StringDelimiter("\"\"\"", multiLine: true),
            StringDelimiter("'''", multiLine: true),
            StringDelimiter("\""),
            StringDelimiter("'"),
        ],
        stringPrefixes: prefixes + prefixes.map { $0.uppercased() },
        attributePrefixes: "@",
        attributeRole: .function
    )
}
