/// POSIX shell / bash / zsh: `#` comments only at a word start, `'…'` without escapes, `$NAME` as `type`
/// (variables have no role of their own). Strings and heredocs do not span lines (approximation).
enum ShellSyntaxRules {
    static let rules = CodeLanguageRules(
        keywords: [
            "alias", "break", "case", "continue", "declare", "do", "done", "elif", "else", "esac", "eval", "exec",
            "exit", "export", "fi", "for", "function", "if", "in", "local", "readonly", "return", "select", "set",
            "shift", "source", "then", "time", "trap", "typeset", "unset", "until", "while",
        ],
        lineComments: ["#"],
        lineCommentNeedsWordBoundary: true,
        strings: [
            StringDelimiter("\""),
            StringDelimiter("'", escapes: false),
        ],
        attributePrefixes: "$",
        attributeRole: .type,
        capitalizedIsType: false
    )
}
