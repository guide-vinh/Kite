import AppKit
import SwiftTerm
import TerminalCore

/// Clear Terminal on the SwiftTerm view (⌘K, brief 49 Peer 4, FR-TERM-27), with the rule of Kite's own engine
/// (`TerminalScreen.clearTerminal()`): the scrollback and the rows above the kept line go, the kept line (the idle
/// prompt's first row, else the cursor's row) moves to the top with the cursor. Done with SwiftTerm's public buffer
/// calls, never by feeding sequences (a sequence the program split across reads would break) and never by writing
/// to the PTY.
extension KiteTerminalView {
    func clearTerminal() {
        let terminal = getTerminal()
        selection.selectNone()
        guard !terminal.isCurrentBufferAlternate else {
            terminal.clearScrollback() // The program owns the alternate screen: only the normal scrollback goes.
            finishClear()
            return
        }
        let screenFirstLine = terminal.buffer.totalLinesTrimmed + SwiftTermPromptLog.lineCount(of: terminal)
            - terminal.rows
        let cursorRow = terminal.getCursorLocation().y
        let keptLine = TerminalCommandBlocks.clearKeptLine(
            cursorLine: screenFirstLine + cursorRow, screenFirstLine: screenFirstLine, records: currentPromptRecords
        )
        let dropped = min(max(keptLine - screenFirstLine, 0), cursorRow)
        terminal.clearScrollback()
        // Each scroll moves the top row into the (now empty) scrollback and adds a blank row at the bottom; the second
        // clear then drops those rows. The cursor stays on its row's text.
        for _ in 0 ..< dropped {
            terminal.scroll()
        }
        terminal.clearScrollback()
        terminal.buffer.y = cursorRow - dropped
        finishClear()
    }

    /// Redraws everything and puts the view, its scroller and its marks back at the live bottom.
    private func finishClear() {
        let terminal = getTerminal()
        terminal.refresh(startRow: 0, endRow: terminal.rows - 1)
        scrollTo(row: 0)
        needsDisplay = true
        updateOverlayScroller()
        updateFailureMarks()
    }
}
