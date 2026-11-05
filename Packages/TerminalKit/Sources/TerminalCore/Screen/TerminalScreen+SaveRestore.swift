import Foundation

/// DECSC/DECRC and SCOSC/SCORC (TE-SCR-07, TE-SEQ-03). The slot belongs to the screen being shown.
extension TerminalScreen {
    /// Saves the cursor position, style, charsets, pending-wrap flag and DECOM into the current screen's slot.
    mutating func saveCursor() {
        savedCursor = TerminalSavedCursor(
            position: cursor,
            styleID: currentStyleID,
            charsets: charsets,
            isWrapPending: isWrapPending,
            originMode: modes.originMode
        )
    }

    /// Restores the current screen's slot; with nothing saved: home, default style, default charsets, DECOM off.
    /// DECAWM is not part of the saved state.
    mutating func restoreCursor() {
        let saved = savedCursor ?? TerminalSavedCursor()
        cursor.row = min(saved.position.row, rows - 1)
        cursor.column = min(saved.position.column, columns - 1)
        currentStyleID = saved.styleID
        charsets = saved.charsets
        modes.originMode = saved.originMode
        isWrapPending = saved.isWrapPending
    }
}
