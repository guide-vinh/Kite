import AppKit

/// The `NSTextField` of a Find in Files popup field. `requestFocus()` takes the keyboard now or, for a field still on
/// its way into the window, just after it joined: the popup's `FocusRestoringAnchorView` joins in the same pass and has
/// to see the responder the keyboard is taken from.
final class FindPopupNativeField: NSTextField {
    private var wantsFocus = false

    override class var cellClass: AnyClass? {
        get {
            FindPopupFieldCell.self
        }
        set {
            super.cellClass = newValue
        }
    }

    func requestFocus() {
        guard window != nil else {
            wantsFocus = true
            return
        }
        takeFocus()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard wantsFocus, window != nil else {
            return
        }
        wantsFocus = false
        Task { @MainActor [weak self] in
            self?.takeFocus()
        }
    }

    /// A field that already edits keeps its selection.
    private func takeFocus() {
        guard let window else {
            return
        }
        if let editor = currentEditor(), window.firstResponder === editor {
            return
        }
        window.makeFirstResponder(self)
    }
}
