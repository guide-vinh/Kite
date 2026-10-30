import AppKit

/// A text field that becomes the window's first responder as soon as it joins a window (the Quick Open card's field
/// takes the keyboard from the editor or the terminal when the card appears).
final class FocusOnAppearTextField: NSTextField {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }
}
