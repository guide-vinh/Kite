/// What is still open at the end of a line, so the next line can continue it.
public enum LineState: Sendable, Hashable {
    /// Nothing open.
    case normal
    /// Inside a block comment; `depth` > 1 only for languages with nested comments (Swift).
    case blockComment(depth: Int)
    /// Inside a string that may span lines (Swift/Python `"""`, JS/TS template literal); it ends at `terminator`.
    case multiLineString(terminator: String, allowsEscapes: Bool)
    /// Inside a Markdown fenced code block opened by `fence` (e.g. ```` ``` ```` or `~~~~`).
    case fencedCode(fence: String)
}
