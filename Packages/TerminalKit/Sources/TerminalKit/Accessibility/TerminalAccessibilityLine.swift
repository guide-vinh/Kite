import TerminalCore

/// One row of the accessibility text (brief T15): where it starts in the whole text and its characters, with the
/// mapping between UTF-16 text indexes and grid columns. Trailing blanks are not part of the line.
struct TerminalAccessibilityLine: Sendable, Equatable {
    /// UTF-16 offset of the line's first character in the whole text.
    let start: Int
    /// The line's characters in column order (wide tails skipped, trailing blanks dropped).
    let segments: [TerminalAccessibilitySegment]

    /// UTF-16 length of the line's text (without the newline after it).
    var length: Int {
        segments.last?.endOffset ?? 0
    }

    /// The text index after the line's last character (where its newline sits, if any).
    var end: Int {
        start + length
    }

    /// The column after the line's last character.
    var endColumn: Int {
        segments.last?.endColumn ?? 0
    }

    /// The text index of the character covering `column` (a wide tail gives its head), or of the first character
    /// right of it; the line's end when `column` is right of the text.
    func index(ofColumn column: Int) -> Int {
        start + (firstSegment { $0.endColumn > column }.map { segments[$0].offset } ?? length)
    }

    /// The text index of the boundary before `column`, for the exclusive end of a column range: a column inside a
    /// wide character gives the index after that character; the line's end when `column` is right of the text.
    func boundaryIndex(beforeColumn column: Int) -> Int {
        start + (firstSegment { $0.column >= column }.map { segments[$0].offset } ?? length)
    }

    /// The character holding text index `index`, or nil at or after the line's end.
    func segment(containing index: Int) -> TerminalAccessibilitySegment? {
        let offset = index - start
        guard offset >= 0, offset < length else {
            return nil
        }
        return firstSegment { $0.endOffset > offset }.map { segments[$0] }
    }

    /// The column where text index `index` sits: its character's head column, or the end column at or after the
    /// line's end.
    func column(atIndex index: Int) -> Int {
        segment(containing: index)?.column ?? endColumn
    }

    /// The first segment for which `predicate` holds, by binary search (`predicate` must be false then true along
    /// the segments).
    private func firstSegment(where predicate: (TerminalAccessibilitySegment) -> Bool) -> Int? {
        var low = 0
        var high = segments.count
        while low < high {
            let middle = (low + high) / 2
            if predicate(segments[middle]) {
                high = middle
            } else {
                low = middle + 1
            }
        }
        return low < segments.count ? low : nil
    }

    /// Reads `row` as a line starting at text index `start`: wide tails skipped, each cluster kept whole, trailing
    /// blanks dropped. Returns the line and its scalars.
    static func reading(_ row: TerminalRow, start: Int) -> (line: Self, scalars: [Unicode.Scalar]) {
        var segments: [TerminalAccessibilitySegment] = []
        var scalars: [Unicode.Scalar] = []
        var kept = (segments: 0, scalars: 0)
        var offset = 0
        for (column, cell) in row.cells.enumerated() {
            if case .wideTail = cell.width {
                continue
            }
            let characters = row.characters(of: cell)
            let length = characters.reduce(0) { $0 + UTF16.width($1) }
            var endColumn = column + 1
            if case .wideHead = cell.width {
                endColumn = min(column + 2, row.columns)
            }
            segments.append(TerminalAccessibilitySegment(
                column: column, endColumn: endColumn, offset: offset, length: length
            ))
            scalars.append(contentsOf: characters)
            offset += length
            if characters != [TerminalCell.blankScalar] {
                kept = (segments.count, scalars.count)
            }
        }
        segments.removeSubrange(kept.segments...)
        scalars.removeSubrange(kept.scalars...)
        return (Self(start: start, segments: segments), scalars)
    }
}
