import Foundation

/// Moving through a logical line (rows joined by soft wraps) for word and line selection (brief T11 A6). Positions
/// here name cells by their head column; wrap padding is skipped.
extension TerminalBufferReader {
    /// The cell after `cell` in its logical line, continuing on the next line after a soft wrap; `nil` at the end.
    func nextCell(after cell: TerminalTextPosition) -> TerminalTextPosition? {
        guard let line = line(cell.line) else {
            return nil
        }
        let next = line.endColumn(of: cell.column)
        if next < line.textEnd {
            return TerminalTextPosition(line: cell.line, column: next)
        }
        guard line.isSoftWrapped, let below = self.line(cell.line + 1), below.textEnd > 0 else {
            return nil
        }
        return TerminalTextPosition(line: cell.line + 1, column: 0)
    }

    /// The cell before `cell` in its logical line, continuing on the previous line when that one is soft-wrapped;
    /// `nil` at the start.
    func previousCell(before cell: TerminalTextPosition) -> TerminalTextPosition? {
        if cell.column > 0, let line = line(cell.line) {
            return TerminalTextPosition(line: cell.line, column: line.headColumn(of: cell.column - 1))
        }
        guard let above = line(cell.line - 1), above.isSoftWrapped, above.textEnd > 0 else {
            return nil
        }
        return TerminalTextPosition(line: cell.line - 1, column: above.headColumn(of: above.textEnd - 1))
    }

    /// The word class of `cell`.
    func wordClass(of cell: TerminalTextPosition) -> TerminalWordClass {
        TerminalWordClass(characters: line(cell.line)?.characters(at: cell.column) ?? [])
    }

    /// The boundaries of the word under `cell` (a position inside `lineRange`): the maximal run of cells of the same
    /// class, across soft wraps, at most `TerminalLimits.maxWordSelectionCells` cells each way; a cell of class
    /// `.other` alone. A wide tail counts as its head.
    func wordSpan(at cell: TerminalTextPosition) -> (start: TerminalTextPosition, end: TerminalTextPosition) {
        let head = TerminalTextPosition(line: cell.line, column: line(cell.line)?.headColumn(of: cell.column) ?? 0)
        let wordClass = wordClass(of: head)
        var first = head
        var last = head
        if wordClass != .other {
            var steps = 0
            while steps < TerminalLimits.maxWordSelectionCells, let previous = previousCell(before: first),
                  self.wordClass(of: previous) == wordClass
            {
                first = previous
                steps += 1
            }
            steps = 0
            while steps < TerminalLimits.maxWordSelectionCells, let next = nextCell(after: last),
                  self.wordClass(of: next) == wordClass
            {
                last = next
                steps += 1
            }
        }
        let end = line(last.line)?.endColumn(of: last.column) ?? last.column + 1
        return (first, TerminalTextPosition(line: last.line, column: end))
    }

    /// The boundaries of the logical line holding `lineNumber`: from the start of its first row (the row after the
    /// last row that is not soft-wrapped) to the end of its last row.
    func logicalLineSpan(at lineNumber: Int) -> (start: TerminalTextPosition, end: TerminalTextPosition) {
        var top = lineNumber
        while let above = line(top - 1), above.isSoftWrapped {
            top -= 1
        }
        var bottom = lineNumber
        while line(bottom)?.isSoftWrapped == true, line(bottom + 1) != nil {
            bottom += 1
        }
        return (TerminalTextPosition(line: top, column: 0), TerminalTextPosition(line: bottom, column: columns))
    }
}
