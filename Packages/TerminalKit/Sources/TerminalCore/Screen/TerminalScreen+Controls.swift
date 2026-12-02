import Foundation

/// C0 controls (TE-SEQ-01) and the index/scroll operations they share with CSI.
extension TerminalScreen {
    /// BS, HT, LF/VT/FF, CR, BEL, SO and SI; every other C0 is ignored.
    mutating func execute(_ byte: UInt8) {
        switch byte {
        case ScreenByte.bel:
            bellCount += 1
            host.noteBell()
        case ScreenByte.bs:
            // From a pending wrap the cursor is on the last column, so this lands on columns − 1 (xterm).
            isWrapPending = false
            cursor.column = max(cursor.column - 1, 0)
        case ScreenByte.ht:
            isWrapPending = false
            cursor.column = nextTabStop(after: cursor.column)
        case ScreenByte.lf, ScreenByte.vt, ScreenByte.ff:
            isWrapPending = false
            index()
            if modes.lineFeedNewLine {
                cursor.column = 0
            }
        case ScreenByte.cr:
            isWrapPending = false
            cursor.column = 0
        case ScreenByte.so:
            charsets.isG1Active = true
        case ScreenByte.si:
            charsets.isG1Active = false
        default:
            break
        }
    }

    /// The next tab stop right of `column`, or the last column when there is none.
    func nextTabStop(after column: Int) -> Int {
        var next = column + 1
        while next < columns {
            if tabStops[next] {
                return next
            }
            next += 1
        }
        return columns - 1
    }

    /// Down one row; at the bottom margin the region scrolls up instead. Below the region it stops at the last row.
    mutating func index() {
        if cursor.row == scrollBottom {
            scrollUp(1)
        } else if cursor.row < rows - 1 {
            cursor.row += 1
        }
    }

    /// RI: up one row; at the top margin the region scrolls down instead. Above the region it stops at the first row.
    mutating func reverseIndex() {
        if cursor.row == scrollTop {
            scrollDown(1)
        } else if cursor.row > 0 {
            cursor.row -= 1
        }
    }

    /// Scrolls the region up by `count` lines (clamped to its height): its top rows are lost and blank rows appear
    /// at its bottom. On the normal screen with the top margin at the first row, the lost rows go to the scrollback
    /// (TE-SCR-09); the alternate screen never feeds it (TE-SCR-08). Only a full-screen scroll of the normal screen
    /// counts as `scrolledUp`.
    mutating func scrollUp(_ count: Int) {
        let height = scrollBottom - scrollTop + 1
        let count = min(count, height)
        guard count > 0 else {
            return
        }
        if scrollTop == 0, !isAlternateScreenActive {
            appendToScrollback(grid[0 ..< count])
        }
        recycleRowsUp(count)
        if isFullScreenRegion, !isAlternateScreenActive {
            scrolledUpLines += count
            shiftDirtyFlagsUp(count)
        } else {
            markDirty(scrollTop ... scrollBottom)
        }
    }

    /// The dirty flags after a full-screen scroll up by `count` (at most `rows`): the flags move up with their rows
    /// and the `count` rows exposed at the bottom are dirty. In place: `removeFirst` and `append(contentsOf:)` were
    /// generic calls per line feed in debug builds, a cost a restored tab pays for every line it feeds (RESTOREPERF).
    private mutating func shiftDirtyFlagsUp(_ count: Int) {
        dirtyFlags.withUnsafeMutableBufferPointer { flags in
            let shift = min(count, flags.count)
            guard let base = flags.baseAddress, shift > 0 else {
                return
            }
            base.update(from: base + shift, count: flags.count - shift)
            (base + flags.count - shift).update(repeating: true, count: shift)
        }
    }

    /// Scrolls the region down by `count` lines (clamped to its height): its bottom rows are lost and blank rows
    /// appear at its top.
    mutating func scrollDown(_ count: Int) {
        let height = scrollBottom - scrollTop + 1
        let count = min(count, height)
        guard count > 0 else {
            return
        }
        grid.removeSubrange(scrollBottom - count + 1 ... scrollBottom)
        let blanks = blankRows(count)
        grid.insert(contentsOf: blanks, at: scrollTop)
        markDirty(scrollTop ... scrollBottom)
    }

    /// Moves the region's top `count` rows to its bottom, blanked with the erase blank: the same rows as removing them
    /// and inserting `blankRows(count)` there, but each row keeps its cell storage, so a scroll allocates nothing.
    /// The rows are blanked with the default blank before `eraseCell()` runs, so a style compaction it may trigger
    /// sees what it would see with the rows removed.
    private mutating func recycleRowsUp(_ count: Int) {
        // A `while` loop: range iteration is a generic call per step in debug builds, paid per line feed.
        var moved = 0
        while moved < count {
            var row = grid.remove(at: scrollTop)
            row.reset(blank: .blank)
            grid.insert(row, at: scrollBottom)
            moved += 1
        }
        noteCellWrites(count * columns)
        let blank = eraseCell()
        guard blank != .blank else {
            return
        }
        for index in scrollBottom - count + 1 ... scrollBottom {
            grid[index].reset(blank: blank)
        }
    }

    /// `count` rows of the erase blank (only the current background, `eraseCell()`).
    mutating func blankRows(_ count: Int) -> ContiguousArray<TerminalRow> {
        noteCellWrites(count * columns)
        return ContiguousArray(repeating: TerminalRow(columns: columns, blank: eraseCell()), count: count)
    }
}
