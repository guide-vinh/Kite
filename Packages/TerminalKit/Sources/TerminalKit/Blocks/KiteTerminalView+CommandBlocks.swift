import AppKit
import SwiftTerm
import TerminalCore

/// Command blocks on the SwiftTerm view (brief 49 Peer 4, FR-TERM-22/23/24/27), with the rules of Kite's own engine
/// (`TerminalCommandBlocks`). The prompt records come from the session (`promptRecords`, scroll-invariant lines);
/// nothing here writes to the PTY.
extension KiteTerminalView {
    /// The session's prompt records now; empty without shell integration or on the alternate buffer.
    var currentPromptRecords: [TerminalPromptRecord] {
        promptRecords?() ?? []
    }

    /// Scrolls so the previous (`older`) or next prompt from the top visible row is the top row (SwiftTerm clamps at
    /// the bottom); `false` when there is none or the view did not move.
    func jumpToPrompt(older: Bool) -> Bool {
        let terminal = getTerminal()
        guard !terminal.isCurrentBufferAlternate else {
            return false
        }
        let base = terminal.buffer.totalLinesTrimmed
        let top = terminal.getTopVisibleRow()
        let records = currentPromptRecords
        guard let target = TerminalCommandBlocks.jumpTarget(from: base + top, older: older, in: records) else {
            return false
        }
        scrollTo(row: target - base)
        return terminal.getTopVisibleRow() != top
    }

    /// The last finished command's output (`TerminalCommandBlocks.lastOutputLines`), as Copy would give it.
    func lastCommandOutput() -> String? {
        let terminal = getTerminal()
        guard !terminal.isCurrentBufferAlternate,
              let lines = TerminalCommandBlocks.lastOutputLines(in: currentPromptRecords)
        else {
            return nil
        }
        return SwiftTermOutputText.text(lines, in: terminal)
    }

    /// Selects the last finished command's output (SwiftTerm's selection, so ⌘C copies it) and scrolls its first row
    /// to the top when it is not all in view.
    func selectLastCommandOutputRows() -> Bool {
        let terminal = getTerminal()
        guard !terminal.isCurrentBufferAlternate,
              let lines = TerminalCommandBlocks.lastOutputLines(in: currentPromptRecords),
              let rows = SwiftTermOutputText.rows(lines, in: terminal),
              let last = SwiftTermOutputText.lastTextRow(in: rows, of: terminal),
              let lastLine = terminal.bufferLine(atRow: last)
        else {
            return false
        }
        let length = SwiftTermOutputText.text(of: lastLine, in: terminal, trimRight: true).count
        // A full last row ends at the next row's start: SwiftTerm clamps an end column to the last column.
        let end = length >= terminal.cols && terminal.bufferLine(atRow: last + 1) != nil
            ? Position(col: 0, row: last + 1) : Position(col: min(length, terminal.cols - 1), row: last)
        selection.setSelection(start: Position(col: 0, row: rows.lowerBound), end: end)
        let top = terminal.getTopVisibleRow()
        if rows.lowerBound < top || last >= top + terminal.rows {
            scrollTo(row: rows.lowerBound)
        }
        needsDisplay = true
        return true
    }

    /// Copies the last finished command's output to the general pasteboard (context menu); nothing without one.
    @objc func copyLastCommandOutput(_: Any?) {
        guard let text = lastCommandOutput(), !text.isEmpty else {
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// Selects the last finished command's output (context menu).
    @objc func selectLastCommandOutput(_: Any?) {
        _ = selectLastCommandOutputRows() // A menu action has no result; the item is disabled when there is nothing.
    }

    /// Copy, Paste and the two output items.
    override func menu(for _: NSEvent) -> NSMenu? {
        TerminalContextMenu.make(for: self)
    }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case TerminalContextMenuAction.selectLastOutput, TerminalContextMenuAction.copyLastOutput:
            !(lastCommandOutput() ?? "").isEmpty
        default:
            super.validateUserInterfaceItem(item)
        }
    }
}
