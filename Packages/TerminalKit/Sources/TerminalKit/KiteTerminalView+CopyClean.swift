import AppKit
import SwiftTerm
import TerminalCore

/// Copy Clean on the SwiftTerm engine (step 50 A11, FR-TERM-70): SwiftTerm's selection text (`getSelection()`, what
/// its Copy puts on the pasteboard) through `TerminalCleanCopy`, on `selectionPasteboard` (the general pasteboard, as
/// SwiftTerm's Copy). The selection and the keyboard focus stay as they are. The copied text is never logged.
extension KiteTerminalView: TerminalCopyCleanActions {
    @objc func copyClean(_: Any?) {
        _ = copyCleanSelection() // A menu action has no result; the item is disabled without a selection.
    }

    /// `false`, and the pasteboard is left alone, when nothing is selected or nothing is left after cleaning.
    func copyCleanSelection() -> Bool {
        guard selectionActive, let selected = getSelection() else {
            return false
        }
        let text = TerminalCleanCopy.clean(selected)
        guard !text.isEmpty else {
            return false
        }
        selectionPasteboard.clearContents()
        selectionPasteboard.setString(text, forType: .string)
        return true
    }
}
