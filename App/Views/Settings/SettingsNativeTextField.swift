import AppKit

/// The `NSTextField` of a Settings text field (`SettingsTextField`). It reports when it takes and gives up the keyboard
/// (`onFocusChange`, from the window's first responder, which covers a click elsewhere, Tab, Return and a responder
/// set by code), and `requestFocus()` takes the keyboard now or, for a field still on its way into the window, just
/// after it joined. Its cell edits with the field's own field editor when it has one (`FindPopupFieldCell`).
final class SettingsNativeTextField: NSTextField {
    var onFocusChange: ((Bool) -> Void)?
    private var wantsFocus = false
    private var reportedFocus = false
    private var responderObservation: NSKeyValueObservation?

    override class var cellClass: AnyClass? {
        get {
            FindPopupFieldCell.self
        }
        set {
            super.cellClass = newValue
        }
    }

    /// The field edits: the window's first responder is its field editor.
    var isEditing: Bool {
        guard let editor = currentEditor() else {
            return false
        }
        return window?.firstResponder === editor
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
        responderObservation = window?.observe(\.firstResponder) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.reportFocus()
            }
        }
        reportFocus()
        guard wantsFocus, window != nil else {
            return
        }
        wantsFocus = false
        Task { @MainActor [weak self] in
            self?.takeFocus()
        }
    }

    private func reportFocus() {
        let hasFocus = isEditing
        guard hasFocus != reportedFocus else {
            return
        }
        reportedFocus = hasFocus
        onFocusChange?(hasFocus)
    }

    private func takeFocus() {
        guard let window, !isEditing else {
            return
        }
        window.makeFirstResponder(self)
    }
}
