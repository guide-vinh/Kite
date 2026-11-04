import Foundation

/// Tab stops (TE-SCR-06): HTS, TBC, CHT, CBT. HT itself is in the C0 controls.
extension TerminalScreen {
    /// Power-on tab stops for `columns`: every `TerminalDefaults.tabStopInterval` columns, not at column 1.
    static func defaultTabStops(columns: Range<Int>) -> ContiguousArray<Bool> {
        ContiguousArray(columns.map { $0 > 0 && $0 % TerminalDefaults.tabStopInterval == 0 })
    }

    /// TBC: 0 (default) clears the stop at the cursor column, 3 clears all. Returns false for another selector.
    mutating func clearTabStops(_ selector: Int) -> Bool {
        switch selector {
        case ScreenByte.clearTabStopAtCursor:
            tabStops[cursor.column] = false
        case ScreenByte.clearAllTabStops:
            tabStops = ContiguousArray(repeating: false, count: columns)
        default:
            return false
        }
        return true
    }

    /// CHT: forward `count` tab stops; the last column when there are no more.
    mutating func forwardTab(_ count: Int) {
        isWrapPending = false
        var remaining = count
        while remaining > 0, cursor.column < columns - 1 {
            cursor.column = nextTabStop(after: cursor.column)
            remaining -= 1
        }
    }

    /// CBT: back `count` tab stops; column 1 when there are no more.
    mutating func backwardTab(_ count: Int) {
        isWrapPending = false
        var remaining = count
        while remaining > 0, cursor.column > 0 {
            cursor.column = previousTabStop(before: cursor.column)
            remaining -= 1
        }
    }

    /// The previous tab stop left of `column`, or column 1 when there is none.
    func previousTabStop(before column: Int) -> Int {
        var previous = column - 1
        while previous > 0 {
            if tabStops[previous] {
                return previous
            }
            previous -= 1
        }
        return 0
    }
}
