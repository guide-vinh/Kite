/// The line-comment marker Toggle Line Comment inserts and removes.
public extension SyntaxLanguage {
    /// `//` for Swift, JavaScript and TypeScript, `#` for Python, shell and YAML; `nil` for languages without a line
    /// comment (JSON, Markdown, plain text), where Toggle Line Comment is unavailable.
    var lineCommentPrefix: String? {
        switch self {
        case .swift, .javaScript, .typeScript: "//"
        case .python, .shell, .yaml: "#"
        case .json, .markdown, .plainText: nil
        }
    }
}
