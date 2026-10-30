/// A language the editor can highlight.
public enum SyntaxLanguage: Sendable, Equatable, Hashable, CaseIterable {
    case swift
    case javaScript
    case typeScript
    case json
    case yaml
    case markdown
    case python
    case shell
    case plainText

    /// The language of a file: its file name or extension first (`LanguageDetectionTable`), then a `#!` shebang
    /// on the first line, else `plainText`.
    public static func detect(fileName: String, firstLine: String?) -> SyntaxLanguage {
        if let language = LanguageDetectionTable.language(forFileName: fileName) {
            return language
        }
        if let firstLine, let language = LanguageDetectionTable.language(forShebang: firstLine) {
            return language
        }
        return .plainText
    }

    /// The tokenizer for this language (cheap to create; rule tables are shared constants).
    public var tokenizer: any SyntaxTokenizer {
        switch self {
        case .swift: CodeTokenizer(rules: SwiftSyntaxRules.rules)
        case .javaScript: CodeTokenizer(rules: JavaScriptSyntaxRules.rules)
        case .typeScript: CodeTokenizer(rules: TypeScriptSyntaxRules.rules)
        case .python: CodeTokenizer(rules: PythonSyntaxRules.rules)
        case .shell: CodeTokenizer(rules: ShellSyntaxRules.rules)
        case .json: JSONTokenizer()
        case .yaml: YAMLTokenizer()
        case .markdown: MarkdownTokenizer()
        case .plainText: PlainTextTokenizer()
        }
    }
}
