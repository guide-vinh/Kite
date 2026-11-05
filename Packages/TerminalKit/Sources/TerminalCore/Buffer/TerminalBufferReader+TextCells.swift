import Foundation

/// Reading lines as characters for find and link detection (brief T12 A2/A4).
extension TerminalBufferReader {
    /// The characters of line `number` in reading order; empty outside `lineRange`. Wide tails and wrap padding are
    /// skipped. When the line is not soft-wrapped (the end of a logical line), its trailing blanks are dropped: like
    /// copy, they are not text.
    func textCells(ofLine number: Int) -> [TerminalTextCell] {
        guard let line = line(number) else {
            return []
        }
        var cells: [TerminalTextCell] = []
        cells.reserveCapacity(line.textEnd)
        var column = 0
        while column < line.textEnd {
            let end = line.endColumn(of: column)
            cells.append(TerminalTextCell(line: number, column: column, end: end, scalars: line.characters(at: column)))
            column = max(end, column + 1)
        }
        if !line.isSoftWrapped {
            while cells.last?.scalars == [TerminalCell.blankScalar] {
                cells.removeLast()
            }
        }
        return cells
    }

    /// The lines a link detection around line `number` reads: the logical line holding it, cut to at most `maxRows`
    /// rows, of which at most half lie above `number` (brief T12 A2). Empty outside `lineRange`.
    func linkDetectionWindow(around number: Int, maxRows: Int) -> Range<Int> {
        guard lineRange.contains(number), maxRows > 0 else {
            return number ..< number
        }
        var top = number
        while number - top < maxRows / 2, let above = line(top - 1), above.isSoftWrapped {
            top -= 1
        }
        var bottom = number
        while bottom - top + 1 < maxRows, line(bottom)?.isSoftWrapped == true, line(bottom + 1) != nil {
            bottom += 1
        }
        return top ..< bottom + 1
    }
}
