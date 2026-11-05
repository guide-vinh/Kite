import AppKit
import TerminalCore

/// Copy (brief T11 B, TE-IN-10): the selection's text (`TerminalSelectionText`) on the view's pasteboard as plain
/// text only. The copied text is never logged.
extension TerminalGridView {
    @objc func copy(_: Any?) {
        guard let selection, !selection.isEmpty else {
            return
        }
        let text = TerminalSelectionText.text(of: selection, in: engine.reader())
        guard !text.isEmpty else {
            return
        }
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
