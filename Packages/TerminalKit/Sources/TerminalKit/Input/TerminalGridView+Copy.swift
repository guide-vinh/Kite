import AppKit
import TerminalCore

/// Copy (brief T11 B, TE-IN-10): the selection's text (`TerminalSelectionText`) on the view's pasteboard as plain
/// text only. The copied text is never logged.
extension TerminalGridView {
    @objc func copy(_: Any?) {
        guard let selection, !selection.isEmpty else {
            return
        }
        let text = copiedText(of: selection)
        guard !text.isEmpty else {
            return
        }
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    /// The text Copy puts on the pasteboard for `selection`; with `lines`, only its part on those absolute lines
    /// (the accessibility selected text, T15). One path for both, so they join soft wraps and trim blanks alike.
    func copiedText(of selection: TerminalSelection, lines: Range<Int>? = nil) -> String {
        TerminalSelectionText.text(of: selection, in: engine.reader(), lines: lines)
    }
}
