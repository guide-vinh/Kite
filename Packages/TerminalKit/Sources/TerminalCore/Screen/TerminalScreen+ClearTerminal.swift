import Foundation

/// Clear Terminal (⌘K, brief 49 Peer 4, FR-TERM-27), as Terminal.app does it: the host's own action, never a sequence
/// from the program, and nothing is sent to the shell.
extension TerminalScreen {
    /// On the normal screen: the scrollback and the rows above the kept line are dropped, the rows from the kept
    /// line down move to the top (the cursor with them) and blank rows fill the bottom. The kept line is the idle
    /// prompt's first row, else the cursor's row (`TerminalCommandBlocks.clearKeptLine`). The shell marks of the
    /// dropped rows go with them; the kept prompt keeps its own. Line numbers move on past every dropped line, so the
    /// kept row keeps its absolute number.
    ///
    /// On the alternate screen the program owns what is shown: only the normal screen's scrollback is dropped.
    mutating func clearTerminal() {
        closeAgentTurn()
        guard !isAlternateScreenActive else {
            clearScrollback()
            needsFullRedraw = true
            return
        }
        let screenFirstLine = firstLineNumber + scrollback.count
        let keptLine = TerminalCommandBlocks.clearKeptLine(
            cursorLine: screenFirstLine + cursor.row, screenFirstLine: screenFirstLine, records: shellPromptRecords()
        )
        let dropped = min(max(keptLine - screenFirstLine, 0), cursor.row)
        clearScrollback()
        if dropped > 0 {
            grid.removeFirst(dropped)
            grid.append(contentsOf: repeatElement(TerminalRow(columns: columns), count: dropped))
            cursor.row -= dropped
            if var saved = savedCursor {
                saved.position.row = max(saved.position.row - dropped, 0)
                savedCursor = saved
            }
            firstLineNumber += dropped
        }
        needsFullRedraw = true
    }
}
