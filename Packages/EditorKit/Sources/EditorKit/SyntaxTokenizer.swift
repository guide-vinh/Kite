/// Splits one line into highlighted tokens (pure, never fails).
///
/// `line` is the line's text without its `\n` (a trailing `\r` from a mixed-ending file is treated as whitespace).
/// Implementations must accept any input (unterminated strings, emoji, combining marks, lone `\r`) and only
/// return in-bounds, non-empty, sorted ranges.
public protocol SyntaxTokenizer: Sendable {
    func tokenize(line: String, startState: LineState) -> SyntaxLineResult
}
