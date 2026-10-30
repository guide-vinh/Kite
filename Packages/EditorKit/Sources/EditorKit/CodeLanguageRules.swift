/// The table that drives `CodeTokenizer` for one C-like or script language.
struct CodeLanguageRules: Sendable {
    /// Words highlighted as `keyword` (checked before the capitalized-type rule).
    let keywords: Set<[UInt16]>
    let lineCommentPrefixes: [[UInt16]]
    /// The line comment only starts at the beginning of the line or after whitespace (shell: `a#b` is a word).
    let lineCommentNeedsWordBoundary: Bool
    let blockCommentOpen: [UInt16]?
    let blockCommentClose: [UInt16]?
    let nestedBlockComments: Bool
    /// Tried in order, so longer openers (`"""`) come before shorter ones (`"`).
    let stringDelimiters: [StringDelimiter]
    /// Swift raw strings: `#"…"#`, `##"""…"""##` (escapes off).
    let supportsHashRawStrings: Bool
    /// Identifiers that turn the following quote into a string (Python `r`, `f`, `b`, ...).
    let stringPrefixes: Set<[UInt16]>
    /// Units that, followed by an identifier, form one token in `attributeRole` (`@MainActor`, `#if`, `$HOME`).
    let attributePrefixes: Set<UInt16>
    let attributeRole: SyntaxTokenRole
    /// Identifiers starting with an uppercase ASCII letter are `type`.
    let capitalizedIsType: Bool
    /// Extra units allowed in identifiers (JS `$`).
    let extraIdentifierUnits: Set<UInt16>

    init(
        keywords: [String],
        lineComments: [String],
        lineCommentNeedsWordBoundary: Bool = false,
        blockComment: (open: String, close: String)? = nil,
        nestedBlockComments: Bool = false,
        strings: [StringDelimiter],
        supportsHashRawStrings: Bool = false,
        stringPrefixes: [String] = [],
        attributePrefixes: String = "",
        attributeRole: SyntaxTokenRole = .keyword,
        capitalizedIsType: Bool = true,
        extraIdentifierUnits: String = ""
    ) {
        self.keywords = Set(keywords.map { Array($0.utf16) })
        lineCommentPrefixes = lineComments.map { Array($0.utf16) }
        self.lineCommentNeedsWordBoundary = lineCommentNeedsWordBoundary
        blockCommentOpen = blockComment.map { Array($0.open.utf16) }
        blockCommentClose = blockComment.map { Array($0.close.utf16) }
        self.nestedBlockComments = nestedBlockComments
        stringDelimiters = strings
        self.supportsHashRawStrings = supportsHashRawStrings
        self.stringPrefixes = Set(stringPrefixes.map { Array($0.utf16) })
        self.attributePrefixes = Set(attributePrefixes.utf16)
        self.attributeRole = attributeRole
        self.capitalizedIsType = capitalizedIsType
        self.extraIdentifierUnits = Set(extraIdentifierUnits.utf16)
    }
}
