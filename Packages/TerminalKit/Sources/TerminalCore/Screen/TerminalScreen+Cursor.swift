import Foundation

/// Cursor movement, clamped to the grid (TE-SCR-13). Every movement clears the pending-wrap flag.
extension TerminalScreen {
    /// Moves to `row`, `column` (0-based), each clamped to the grid.
    mutating func moveTo(row: Int, column: Int) {
        isWrapPending = false
        cursor.row = min(max(row, 0), rows - 1)
        cursor.column = min(max(column, 0), columns - 1)
    }

    /// CUU: up `count` rows, stopping at the top margin when the cursor starts at or below it.
    mutating func moveUp(_ count: Int) {
        let top = cursor.row >= scrollTop ? scrollTop : 0
        isWrapPending = false
        cursor.row = max(cursor.row - count, top)
    }

    /// CUD: down `count` rows, stopping at the bottom margin when the cursor starts at or above it.
    mutating func moveDown(_ count: Int) {
        let bottom = cursor.row <= scrollBottom ? scrollBottom : rows - 1
        isWrapPending = false
        cursor.row = min(cursor.row + count, bottom)
    }
}
