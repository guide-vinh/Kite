import AppKit

/// The find field's own field editor (brief T12 B3). While the field is being edited the field editor is the first
/// responder, and an `NSTextView` would handle the menu's text-finder actions (Find Next ⌘G, Find Previous ⇧⌘G, Find…
/// ⌘F) itself; this one forwards them to the terminal view instead, so they keep working while the user types. Their
/// menu validation is forwarded too (T12w A: the App's find items validate against the first responder).
final class TerminalFindFieldEditor: NSTextView {
    /// Where text-finder actions go (the terminal view).
    weak var finderTarget: NSResponder?

    override func performTextFinderAction(_ sender: Any?) {
        finderTarget?.performTextFinderAction(sender)
    }

    /// Text-finder actions validate as the terminal view does (nothing to forward to: disabled); everything else as
    /// a text view.
    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        guard item.action == #selector(performTextFinderAction(_:)) else {
            return super.validateUserInterfaceItem(item)
        }
        guard let finderTarget else {
            return false
        }
        guard let validator = finderTarget as? any NSUserInterfaceValidations else {
            return true
        }
        return validator.validateUserInterfaceItem(item)
    }
}
