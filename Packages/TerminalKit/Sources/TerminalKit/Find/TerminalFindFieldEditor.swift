import AppKit

/// The find field's own field editor (brief T12 B3). While the field is being edited the field editor is the first
/// responder, and an `NSTextView` would handle the menu's text-finder actions (Find Next ⌘G, Find Previous ⇧⌘G, Find…
/// ⌘F) itself; this one forwards them to the terminal view instead, so they keep working while the user types.
final class TerminalFindFieldEditor: NSTextView {
    /// Where text-finder actions go (the terminal view).
    weak var finderTarget: NSResponder?

    override func performTextFinderAction(_ sender: Any?) {
        finderTarget?.performTextFinderAction(sender)
    }
}
