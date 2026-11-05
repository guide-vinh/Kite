import Foundation

/// Streams the characters of logical lines and reports non-overlapping occurrences of a query (brief T12 A4).
///
/// Keeps only the last `query.count` characters, so a logical line of any length costs bounded memory. Matches are
/// accepted leftmost first and never overlap [design choice]: `aa` in `aaa` matches once, at the start.
struct TerminalSearchMatcher {
    private let query: [[Unicode.Scalar]]
    private var cells: [TerminalTextCell] = []
    private var keys: [[Unicode.Scalar]] = []
    /// Characters fed since the last match ended (or since the logical line started).
    private var sinceMatch: Int

    /// A matcher for the character keys `query` (non-empty).
    init(query: [[Unicode.Scalar]]) {
        self.query = query
        sinceMatch = query.count
    }

    /// Starts a new logical line: no match continues across it.
    mutating func startLogicalLine() {
        cells.removeAll(keepingCapacity: true)
        keys.removeAll(keepingCapacity: true)
        sinceMatch = query.count
    }

    /// Feeds the next character `cell` with its key; returns the match that ends with it, if any.
    mutating func feed(_ cell: TerminalTextCell, key: [Unicode.Scalar]) -> TerminalSearchMatch? {
        cells.append(cell)
        keys.append(key)
        if cells.count > query.count {
            cells.removeFirst()
            keys.removeFirst()
        }
        sinceMatch += 1
        guard sinceMatch >= query.count, keys.count == query.count, keys == query else {
            return nil
        }
        sinceMatch = 0
        return TerminalSearchMatch(cellRanges: TerminalTextCell.ranges(of: cells))
    }
}
