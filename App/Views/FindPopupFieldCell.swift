import AppKit

/// The cell of a Find in Files popup field: it edits with `fieldEditor` when it has one, else with the window's shared
/// field editor.
final class FindPopupFieldCell: NSTextFieldCell {
    var fieldEditor: NSTextView?

    override func fieldEditor(for controlView: NSView) -> NSTextView? {
        fieldEditor ?? super.fieldEditor(for: controlView)
    }
}
