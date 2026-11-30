import AppKit

/// The cell of a field that may edit with a field editor of its own (Find in Files popup fields, Settings fields, a
/// card's query field): it edits with `fieldEditor` when it has one, else with the window's shared field editor.
final class FindPopupFieldCell: NSTextFieldCell {
    var fieldEditor: NSTextView?

    override func fieldEditor(for controlView: NSView) -> NSTextView? {
        fieldEditor ?? super.fieldEditor(for: controlView)
    }
}
