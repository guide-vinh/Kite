import Foundation

/// Erase, insert and delete of characters and lines (TE-SEQ-08). Cut wide pairs are blanked whole; blanked cells
/// take only the current background (background-colour erase, `eraseCell()`). Each of these clears the pending-wrap
/// flag, except ED 3.
extension TerminalScreen {
    /// ED. Returns false for an unknown selector. ED 3 clears the scrollback only (screen, cursor and pending wrap
    /// untouched).
    mutating func eraseInDisplay(_ selector: Int) -> Bool {
        guard let extent = EraseExtent(rawValue: selector) else {
            return false
        }
        let row = cursor.row
        let blank = extent == .scrollback ? TerminalCell.blank : eraseCell()
        switch extent {
        case .toEnd:
            eraseCells(row: row, cursor.column ..< columns, blank: blank)
            eraseRows(row + 1 ..< rows, blank: blank)
        case .toStart:
            eraseRows(0 ..< row, blank: blank)
            eraseCells(row: row, 0 ..< cursor.column + 1, blank: blank)
        case .all:
            eraseRows(0 ..< rows, blank: blank)
        case .scrollback:
            clearScrollback()
            return true
        }
        isWrapPending = false
        return true
    }

    /// EL. Returns false for an unknown selector (EL has no 3).
    mutating func eraseInLine(_ selector: Int) -> Bool {
        let range: Range<Int>
        switch EraseExtent(rawValue: selector) {
        case .toEnd: range = cursor.column ..< columns
        case .toStart: range = 0 ..< cursor.column + 1
        case .all: range = 0 ..< columns
        case .scrollback, nil: return false
        }
        eraseCells(row: cursor.row, range, blank: eraseCell())
        isWrapPending = false
        return true
    }

    /// ECH: blanks `count` cells from the cursor (clamped to the row); the cursor stays.
    mutating func eraseCharacters(_ count: Int) {
        let end = cursor.column + min(count, columns - cursor.column)
        eraseCells(row: cursor.row, cursor.column ..< end, blank: eraseCell())
        isWrapPending = false
    }

    /// ICH: inserts `count` blanks at the cursor, shifting the rest of the row right.
    mutating func insertCharacters(_ count: Int) {
        let blank = eraseCell()
        grid[cursor.row].insertBlanks(at: cursor.column, count: count, blank: blank)
        noteCellWrites(min(count, columns - cursor.column))
        markDirty(cursor.row)
        isWrapPending = false
    }

    /// DCH: deletes `count` cells at the cursor, shifting the rest of the row left.
    mutating func deleteCharacters(_ count: Int) {
        let blank = eraseCell()
        grid[cursor.row].deleteCells(at: cursor.column, count: count, blank: blank)
        noteCellWrites(min(count, columns - cursor.column))
        markDirty(cursor.row)
        isWrapPending = false
    }

    /// IL: inserts `count` blank rows at the cursor row inside the scroll region; rows pushed past the bottom
    /// margin are lost. The cursor goes to column 1 (ECMA-48 §8.3.67). Nothing happens outside the region.
    mutating func insertLines(_ count: Int) {
        guard cursor.row >= scrollTop, cursor.row <= scrollBottom else {
            return
        }
        let count = min(count, scrollBottom - cursor.row + 1)
        grid.removeSubrange(scrollBottom - count + 1 ... scrollBottom)
        let blanks = blankRows(count)
        grid.insert(contentsOf: blanks, at: cursor.row)
        markDirty(cursor.row ... scrollBottom)
        cursor.column = 0
        isWrapPending = false
    }

    /// DL: deletes `count` rows at the cursor row inside the scroll region; blank rows appear at the bottom margin.
    /// The cursor goes to column 1 (ECMA-48 §8.3.32). Nothing happens outside the region.
    mutating func deleteLines(_ count: Int) {
        guard cursor.row >= scrollTop, cursor.row <= scrollBottom else {
            return
        }
        let count = min(count, scrollBottom - cursor.row + 1)
        grid.removeSubrange(cursor.row ..< cursor.row + count)
        let blanks = blankRows(count)
        grid.insert(contentsOf: blanks, at: scrollBottom - count + 1)
        markDirty(cursor.row ... scrollBottom)
        cursor.column = 0
        isWrapPending = false
    }

    // MARK: Helpers

    /// Sets `range` of `row` to `blank`; erasing the last column also clears the row's soft-wrap mark.
    private mutating func eraseCells(row: Int, _ range: Range<Int>, blank: TerminalCell) {
        grid[row].erase(range, blank: blank)
        noteCellWrites(range.count)
        if range.upperBound >= columns {
            grid[row].isSoftWrapped = false
        }
        markDirty(row)
    }

    private mutating func eraseRows(_ range: Range<Int>, blank: TerminalCell) {
        for row in range {
            eraseCells(row: row, 0 ..< columns, blank: blank)
        }
    }
}
