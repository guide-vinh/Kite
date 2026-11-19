import AppKit
import TerminalCore

/// Keeping the selection while a program redraws (brief KE-A, the SEL1 rule on the own engine): output keeps it while
/// its selected characters are unchanged (`TerminalSelectionSnapshot`, read again only for the selected rows a frame
/// dirtied); a frame never clears it while a selecting press is under way, and the release checks it once before copy
/// on select. Frames held by synchronized output (2026) are not checked: only published frames reach `followOutput`.
extension TerminalGridView {
    /// Reads the selected text of the new selection's on-screen lines (from `selection`'s `didSet`).
    func takeSelectionSnapshot() {
        selectionSnapshot = selection.map { TerminalSelectionSnapshot(selection: $0, reader: engine.reader()) }
    }

    /// False when `frame` clears the selection; true without a selection and during a selecting press.
    func frameKeepsSelection(_ frame: TerminalFrame, lines: TerminalLineNumbers) -> Bool {
        guard let selection, mouse.gesture != .selecting else {
            return true
        }
        guard var snapshot = selectionSnapshot, snapshot.selection == selection else {
            return false
        }
        let screen = TerminalSelectionScreen(
            screenFirstLine: lines.screenFirstLine,
            firstLineNumber: lines.firstLineNumber,
            rows: lines.rows,
            columns: frame.columns,
            isAlternateScreen: lines.isAlternateScreen
        )
        let changes = frame.changes
        let keeps = snapshot.keeps(
            after: changes.needsFullRedraw ? nil : changes.dirtyRows,
            scrollbackCleared: changes.scrollbackCleared,
            on: screen,
            reader: { engine.reader() }
        )
        selectionSnapshot = snapshot
        return keeps
    }

    /// At the release of a selecting press: the frames during the press did not check the selection, so every
    /// on-screen selected line (and every line that left the screen) is checked once against the buffer now.
    func checkSelectionAfterPress() {
        guard let selection, var snapshot = selectionSnapshot, snapshot.selection == selection else {
            return
        }
        let reader = engine.reader()
        let keeps = snapshot.keeps(
            after: nil, scrollbackCleared: false, on: TerminalSelectionScreen(reader: reader), reader: { reader }
        )
        selectionSnapshot = snapshot
        if !keeps {
            clearSelectionAfterOutput()
        }
    }

    /// Drops the selection output changed, redraws and tells accessibility.
    func clearSelectionAfterOutput() {
        selection = nil
        invalidate([bounds])
        accessibilitySelectionDidChange()
    }
}
