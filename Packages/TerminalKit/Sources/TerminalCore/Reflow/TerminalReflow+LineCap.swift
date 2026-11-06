import Foundation

/// The cap on the logical lines a reflow rejoins (brief T18 fix round 1, item 3; SEC-02). A logical line is
/// gathered back to front from the scrollback only while it stays within `lineCellCap` cells; the soft wrap at the
/// line where the walk stopped is treated as a hard break: the older part is reflowed as a logical line of its own
/// (itself capped the same way). So one reflow never holds more than about `lineCellCap` `ReflowCell`s for a line,
/// however long the run without a line break that the program printed. Lines within the cap reflow as before.
extension TerminalReflow {
    /// The first scrollback line of the logical line that ends just before scrollback line `end` (or, with
    /// `end == scrollback.count`, continues into the grid), already holding `cells` cells: the walk back over
    /// soft-wrapped lines stops before a line that would take the total over `lineCellCap`.
    func lineStart(before end: Int, cells: Int) -> Int {
        var start = end
        var total = cells
        while start > 0 {
            let previous = scrollback.line(at: start - 1)
            guard previous.isSoftWrapped else {
                break
            }
            let width = Self.reflowCells(of: previous)
            guard total + width <= lineCellCap else {
                break
            }
            total += width
            start -= 1
        }
        return start
    }

    /// The cells of the grid rows of the first logical line on the grid (row 0 and the rows it soft-wraps into).
    func firstGridLineCells() -> Int {
        var cells = 0
        for row in grid {
            cells += row.cells.count
            guard row.isSoftWrapped else {
                break
            }
        }
        return cells
    }

    /// The most `ReflowCell`s scrollback line `line` adds to a logical line: its stored cells, or, when it is
    /// soft-wrapped, the blanks up to its row's width as well (`ReflowLine.append(scrollbackLine:keys:)`).
    static func reflowCells(of line: TerminalScrollbackLine) -> Int {
        max(line.columns, Int(line.wrapColumns))
    }
}
