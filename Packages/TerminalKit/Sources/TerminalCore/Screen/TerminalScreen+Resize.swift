import Foundation

/// Resize without reflow (brief T4 round B item 8). T13 replaces it with reflow for the normal screen.
extension TerminalScreen {
    /// Changes the size of both screens to `columns` × `rows`, each clamped to `1 … TerminalLimits.maxColumns` /
    /// `maxRows`. A resize to the current size does nothing.
    ///
    /// - Columns are cropped or padded; a wide character cut at the new edge is blanked.
    /// - When rows shrink, rows are dropped from the top only as far as needed to keep the cursor on the screen,
    ///   the rest from the bottom (the same rows on both screens); when rows grow, blank rows are added at the bottom.
    ///   The normal screen's rows dropped from the top go to the scrollback (with their old width), whichever screen
    ///   is shown.
    /// - The cursor and the saved cursors are clamped. A pending wrap stays pending only when the column after the
    ///   cursor is still past the edge; otherwise the cursor moves to that column.
    /// - The scroll region becomes the whole screen; tab stops are kept, with default stops in new columns.
    /// - Sets `needsFullRedraw`.
    public mutating func resize(columns: Int, rows: Int) {
        let newColumns = min(max(columns, 1), TerminalLimits.maxColumns)
        let newRows = min(max(rows, 1), TerminalLimits.maxRows)
        guard newColumns != self.columns || newRows != self.rows else {
            return
        }
        let droppedTop = max(cursor.row - (newRows - 1), 0)
        appendToScrollback((isAlternateScreenActive ? inactiveGrid : grid).prefix(droppedTop))
        grid = Self.resized(grid, columns: newColumns, rows: newRows, droppingTop: droppedTop)
        inactiveGrid = Self.resized(inactiveGrid, columns: newColumns, rows: newRows, droppingTop: droppedTop)
        let oldColumns = self.columns
        self.columns = newColumns
        self.rows = newRows
        cursor.row -= droppedTop
        clampCursorAndSavedCursors()
        resetScrollRegion()
        tabStops = newColumns <= oldColumns
            ? ContiguousArray(tabStops.prefix(newColumns))
            : tabStops + Self.defaultTabStops(columns: oldColumns ..< newColumns)
        dirtyFlags = ContiguousArray(repeating: false, count: newRows)
        needsFullRedraw = true
        endPrintSequence()
    }

    private mutating func clampCursorAndSavedCursors() {
        (cursor, isWrapPending) = clamped(cursor, isWrapPending: isWrapPending)
        savedCursor = savedCursor.map(clamped)
        inactiveSavedCursor = inactiveSavedCursor.map(clamped)
    }

    /// Clamps `position` to the grid. A pending wrap means the next character goes one column right of the cursor:
    /// when that column now exists, the cursor moves there and the wrap is no longer pending; otherwise the cursor
    /// sits on the new last column with the wrap still pending.
    private func clamped(_ position: TerminalCursorPosition, isWrapPending: Bool) -> (TerminalCursorPosition, Bool) {
        let column = isWrapPending ? position.column + 1 : position.column
        let clamped = TerminalCursorPosition(row: min(position.row, rows - 1), column: min(column, columns - 1))
        return (clamped, isWrapPending && column >= columns)
    }

    private func clamped(_ saved: TerminalSavedCursor) -> TerminalSavedCursor {
        var saved = saved
        (saved.position, saved.isWrapPending) = clamped(saved.position, isWrapPending: saved.isWrapPending)
        return saved
    }

    private static func resized(
        _ grid: ContiguousArray<TerminalRow>,
        columns: Int,
        rows: Int,
        droppingTop droppedTop: Int
    ) -> ContiguousArray<TerminalRow> {
        var grid = grid
        grid.removeFirst(min(droppedTop, grid.count))
        if grid.count > rows {
            grid.removeLast(grid.count - rows)
        }
        for index in grid.indices {
            grid[index].resize(columns: columns)
        }
        if grid.count < rows {
            grid.append(contentsOf: repeatElement(TerminalRow(columns: columns), count: rows - grid.count))
        }
        return grid
    }
}
