import AppKit

/// The find field's cell (brief T12 B3): a standard search field cell that edits through `TerminalFindFieldEditor`, so
/// text-finder actions reach the terminal view while the field is focused.
final class TerminalFindFieldCell: NSSearchFieldCell {
    /// The field editor the window uses for the find field.
    lazy var editor: TerminalFindFieldEditor = {
        let editor = TerminalFindFieldEditor()
        editor.isFieldEditor = true
        return editor
    }()

    override func fieldEditor(for _: NSView) -> NSTextView? {
        editor
    }
}
