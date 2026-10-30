/// What a highlighted piece of text is. Plain text has no token.
public enum SyntaxTokenRole: Sendable, Equatable, Hashable, CaseIterable {
    case keyword
    case string
    case comment
    case number
    case type
    case function
    case punctuation
}
