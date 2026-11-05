import Foundation

/// The scroll region (DECSTBM, TE-SEQ-12) and origin mode (DECOM, TE-SCR-05).
extension TerminalScreen {
    /// DECSTBM `CSI t ; b r`: missing or 0 means the screen edge; a bottom past the screen is clamped to the last
    /// row. An invalid region (`t ≥ b`) is ignored. On success the cursor goes home (honouring DECOM).
    mutating func setScrollRegion(_ sequence: CSISequence) {
        let top = sequence.count(at: 0) - 1
        let bottomValue = sequence.value(at: 1) ?? 0
        let bottom = (bottomValue > 0 ? min(bottomValue, rows) : rows) - 1
        guard top < bottom else {
            return
        }
        scrollTop = top
        scrollBottom = bottom
        moveTo(originRow: 0, column: 0)
    }

    /// The row that addressed row 0 means: the top margin with DECOM on, else the first row.
    var originTop: Int {
        modes.originMode ? scrollTop : 0
    }

    /// Moves to `row` counted from the origin (the top margin with DECOM on) and `column`. With DECOM on the row is
    /// clamped to the scroll region, else to the grid.
    mutating func moveTo(originRow row: Int, column: Int) {
        if modes.originMode {
            moveTo(row: min(max(scrollTop + row, scrollTop), scrollBottom), column: column)
        } else {
            moveTo(row: row, column: column)
        }
    }

    /// Sets or resets DECOM; either way the cursor goes home.
    mutating func setOriginMode(_ isSet: Bool) {
        modes.originMode = isSet
        moveTo(originRow: 0, column: 0)
    }

    /// Resets the scroll region to the whole screen.
    mutating func resetScrollRegion() {
        scrollTop = 0
        scrollBottom = rows - 1
    }
}
