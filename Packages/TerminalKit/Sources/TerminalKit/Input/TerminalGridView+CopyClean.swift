import AppKit
import TerminalCore

/// Copy Clean on the Kite engine (step 50 A11, FR-TERM-70): the text Copy would put on the pasteboard
/// (`copiedText(of:)`), through `TerminalCleanCopy`, on the view's pasteboard as plain text only. The selection and
/// the keyboard focus stay as they are. The copied text is never logged.
extension TerminalGridView: TerminalCopyCleanActions {
    @objc func copyClean(_: Any?) {
        _ = copyCleanSelection() // A menu action has no result; the item is disabled without a selection.
    }

    /// `false`, and the pasteboard is left alone, when nothing is selected or nothing is left after cleaning.
    func copyCleanSelection() -> Bool {
        guard let selection, !selection.isEmpty else {
            return false
        }
        let text = TerminalCleanCopy.clean(copiedText(of: selection))
        guard !text.isEmpty else {
            return false
        }
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        return true
    }
}
