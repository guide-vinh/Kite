/// Text ranges as grid cells, for `accessibilityFrame(for:)` (brief T15).
extension TerminalAccessibilityText {
    /// The cells `range` (clamped to the text) covers, one column span per row in row order. A row in the middle of
    /// the range spans its whole text; a newline adds nothing right of its line's text. An empty range gives one
    /// empty span where its index sits. Empty when there are no lines.
    func cellSpans(for range: Range<Int>) -> [(row: Int, columns: Range<Int>)] {
        guard !lines.isEmpty else {
            return []
        }
        let lower = min(max(range.lowerBound, 0), length)
        let upper = min(max(range.upperBound, lower), length)
        let first = line(forCharacterIndex: lower)
        let firstColumn = lines[first].column(atIndex: lower)
        guard upper > lower else {
            return [(first, firstColumn ..< firstColumn)]
        }
        let last = line(forCharacterIndex: upper - 1)
        return (first ... last).map { row in
            let line = lines[row]
            let from = row == first ? firstColumn : 0
            let to = row == last ? line.segment(containing: upper - 1)?.endColumn ?? line.endColumn : line.endColumn
            return (row, from ..< max(from, to))
        }
    }
}
