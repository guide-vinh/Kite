/// What a Find in Files option toggle shows (`FindOptionToggle`): an SF Symbol, or a short monospaced text where no
/// symbol says it. Use Regular Expression is ".*", the sign editors use for regex (UX2-32: the "asterisk" symbol read
/// as a wildcard). Pure.
enum FindOptionGlyph: Equatable {
    case symbol(String)
    case text(String)

    static let matchCase = Self.symbol(SymbolName.matchCase)
    static let wholeWord = Self.symbol(SymbolName.wholeWord)
    static let regularExpression = Self.text(".*")
}
