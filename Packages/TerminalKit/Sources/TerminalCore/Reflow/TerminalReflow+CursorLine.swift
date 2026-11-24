import Foundation

/// While a line editor waits at the cursor (`keepsAnchorLine`: bracketed paste on, normal screen shown), the logical
/// line that holds the anchor is not wrapped again (brief G1-B2): its grid rows stay rows, each cropped or padded to
/// the new width, and the cursor keeps its row in the line, its column clamped. The editor owns that line: zsh, bash
/// and fish redraw the prompt on SIGWINCH by moving up the rows they counted at the old width, so a line wrapped again
/// under them would leave a copy of the prompt above the redraw (narrowing) or let the redraw erase the line above
/// (widening). SwiftTerm (like xterm.js) always leaves the cursor's line alone this way. Without a line editor nobody
/// redraws, so the line is wrapped again and keeps all its text. Part of the line in the scrollback is wrapped as a
/// line of its own.
extension TerminalReflow {
    /// The grid rows of the anchor's logical line: from the row the soft wraps above it start at (row 0 at most) to
    /// the last row it soft-wraps into.
    func cursorLineRows(anchorRow: Int) -> Range<Int> {
        let anchor = min(max(anchorRow, 0), grid.count - 1)
        var first = anchor
        while first > 0, grid[first - 1].isSoftWrapped {
            first -= 1
        }
        var last = anchor
        while last < grid.count - 1, grid[last].isSoftWrapped {
            last += 1
        }
        return first ..< last + 1
    }

    /// Grid row `row` of the cursor's line as one row at the new width: its cells up to the width (a wide character
    /// that would cross the edge is dropped, the old wrap padding is not kept), its soft-wrap mark and shell marks.
    func keptRow(_ row: Int) -> ReflowRow {
        let source = grid[row]
        var line = ReflowLine()
        line.append(row: source, styles: styles)
        var kept = ReflowRow()
        kept.isSoftWrapped = source.isSoftWrapped
        kept.shellMarks = source.shellMarks
        var used = 0
        for cell in line.cells {
            guard used + cell.columns <= columns else {
                break
            }
            kept.cells.append(cell)
            kept.hasContent = kept.hasContent || !cell.isDefaultBlank
            used += cell.columns
        }
        return kept
    }

    /// The column of `target` on its kept row, as a rows-only resize clamps it: a pending wrap stays pending (the
    /// width as column) only while the column after it is still past the edge; otherwise the column is clamped to
    /// the last one.
    func keptColumn(of target: ReflowTarget) -> Int {
        let column = target.isWrapPending ? target.column + 1 : target.column
        guard column >= columns else {
            return column
        }
        return target.isWrapPending ? columns : columns - 1
    }
}
