/// Incremental highlighting state for one document (pure value type).
///
/// Stores each line's end state. After an edit, `replaceLines(in:with:)` marks the edited lines unknown and
/// `relex(from:lines:visit:)` re-tokenizes from there, stopping at the first line *past the unknown ones* whose new
/// end state equals the stored one — every later line would tokenize exactly as before.
///
/// Usage from a text view: on each edit, map the edited character range to the old line range and the new line
/// count, call `replaceLines`, then `relex(from: oldRange.lowerBound, …)` and re-apply the tokens it visits.
public struct LineStateCache: Sendable {
    private let tokenizer: any SyntaxTokenizer
    /// `nil` = not known yet (never lexed, or edited).
    private var endStates: [LineState?]

    /// A cache for a document of `lineCount` lines, all unknown (the first `relex(from: 0, …)` lexes everything).
    public init(tokenizer: any SyntaxTokenizer, lineCount: Int) {
        self.tokenizer = tokenizer
        endStates = Array(repeating: nil, count: max(0, lineCount))
    }

    public var lineCount: Int {
        endStates.count
    }

    /// The stored end state of `line`, or `nil` when it is not known.
    public func endState(ofLine line: Int) -> LineState? {
        endStates.indices.contains(line) ? endStates[line] : nil
    }

    /// The state `line` starts in (`.normal` for the first line or when the previous line is unknown).
    public func startState(ofLine line: Int) -> LineState {
        guard line > 0 else {
            return .normal
        }
        return endState(ofLine: line - 1) ?? .normal
    }

    /// Replaces the lines in `range` (clamped to the document) with `newLineCount` unknown lines.
    public mutating func replaceLines(in range: Range<Int>, with newLineCount: Int) {
        let lower = min(max(0, range.lowerBound), endStates.count)
        let upper = min(max(lower, range.upperBound), endStates.count)
        endStates.replaceSubrange(
            lower ..< upper,
            with: repeatElement(nil, count: max(0, newLineCount))
        )
    }

    /// Re-tokenizes from `line` (moved back to the first unknown line before it, if any) and returns the lines whose
    /// tokens changed and must be re-applied. `lines(i)` returns line `i`'s text without its line break; `visit` is
    /// called with each re-tokenized line's index and tokens, in order.
    @discardableResult
    public mutating func relex(
        from line: Int,
        lines: (Int) -> String,
        visit: (Int, [SyntaxToken]) -> Void = { _, _ in }
    ) -> Range<Int> {
        var start = min(max(0, line), endStates.count)
        while start > 0, endStates[start - 1] == nil {
            start -= 1
        }
        var index = start
        var state = startState(ofLine: start)
        while index < endStates.count {
            let result = tokenizer.tokenize(line: lines(index), startState: state)
            visit(index, result.tokens)
            let previous = endStates[index]
            endStates[index] = result.endState
            state = result.endState
            index += 1
            if previous == result.endState {
                break
            }
        }
        return start ..< index
    }
}
