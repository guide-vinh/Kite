import AppKit

/// The view of `FocusRestoringAnchor`: remembers the window's first responder when it joins the window and makes it
/// first responder again on `restorePreviousFocus()`.
///
/// A field editor (the shared `NSTextView` of a text field) is not remembered: it would be the popup's own query field
/// if SwiftUI focused it before this view joined the window, and it is reassigned to other fields later anyway.
final class FocusRestoringAnchorView: NSView {
    private weak var previousResponder: NSResponder?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else {
            return
        }
        let current = window.firstResponder
        if let textView = current as? NSTextView, textView.isFieldEditor {
            return
        }
        previousResponder = current === window ? nil : current
    }

    /// Makes the remembered responder first responder again, if it is still a visible view of this window.
    func restorePreviousFocus() {
        guard let window, let previous = previousResponder else {
            return
        }
        if let view = previous as? NSView, view.window !== window || view.isHiddenOrHasHiddenAncestor {
            return
        }
        window.makeFirstResponder(previous)
    }
}
