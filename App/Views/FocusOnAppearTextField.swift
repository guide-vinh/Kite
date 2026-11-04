import AppKit

/// A text field that becomes the window's first responder as soon as it joins a window (the Quick Open card's field
/// takes the keyboard from the editor or the terminal when the card appears). It remembers the responder it took the
/// keyboard from, so a card that closes can give it back (`restorePreviousFocus()`).
final class FocusOnAppearTextField: NSTextField {
    private weak var previousResponder: NSResponder?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else {
            return
        }
        let current = window.firstResponder
        if current !== self, current !== currentEditor() {
            previousResponder = current
        }
        window.makeFirstResponder(self)
    }

    /// Makes the responder the field took the keyboard from first responder again, if the field (or its field editor)
    /// still has the keyboard and that responder is still in this window.
    func restorePreviousFocus() {
        guard let window, let previous = previousResponder else {
            return
        }
        let current = window.firstResponder
        guard current === self || (current != nil && current === currentEditor()) else {
            return
        }
        if let view = previous as? NSView, view.window !== window {
            return
        }
        window.makeFirstResponder(previous)
    }
}
