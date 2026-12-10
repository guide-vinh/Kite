import AppKit

/// The query field's own field editor. It sees a key before the text system does, with its modifiers: ↩ and ⇧↩ arrive
/// at the field's delegate as the same `insertNewline:` command, ⌥↑ as two commands, so commands alone cannot do what
/// `FindPopupKeys` asks. While text is being composed (an input method's marked text) every key belongs to the input
/// method.
final class FindPopupFieldEditor: NSTextView {
    /// `true` when the key was used.
    var keyHandler: ((NSEvent) -> Bool)?

    override func keyDown(with event: NSEvent) {
        if !hasMarkedText(), keyHandler?(event) == true {
            return
        }
        super.keyDown(with: event)
    }
}
