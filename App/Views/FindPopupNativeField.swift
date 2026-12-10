import AppKit

/// The `NSTextField` of a Find in Files popup field. `requestFocus()` takes the keyboard now or, for a field still on
/// its way into the window, just after it joined: the popup's `FocusRestoringAnchorView` joins in the same pass and has
/// to see the responder the keyboard is taken from.
///
/// The query field (`takesFocusOnUnhide`) takes the keyboard back when its project is shown again with the popup still
/// open, and no field takes it while its project is hidden (review C M1, as `FocusOnAppearTextField`). Each field
/// edits with its own field editor, which does no text checking (`QueryFieldEditor`).
final class FindPopupNativeField: NSTextField {
    /// Whether the field takes the keyboard when its project is shown again (the query field).
    var takesFocusOnUnhide = false
    /// Whether the popup is still presented (`PopupScrimBehavior.isActive`): a field fading out takes nothing.
    var mayTakeFocus: @MainActor () -> Bool = { true }
    private var wantsFocus = false

    override class var cellClass: AnyClass? {
        get {
            FindPopupFieldCell.self
        }
        set {
            super.cellClass = newValue
        }
    }

    /// Editing begins: the cell has just set its field editor up, text checking included, so it is turned off again
    /// (`QueryFieldEditor`, MAINWAIT).
    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became, let editor = currentEditor() as? NSTextView {
            QueryFieldEditor.turnOffTextChecking(in: editor)
        }
        return became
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

    override func viewDidUnhide() {
        super.viewDidUnhide()
        guard takesFocusOnUnhide, mayTakeFocus() else {
            return
        }
        takeFocus()
    }

    /// A field that already edits keeps its selection; a field inside a hidden project takes nothing.
    private func takeFocus() {
        guard let window, !isHiddenOrHasHiddenAncestor else {
            return
        }
        if let editor = currentEditor(), window.firstResponder === editor {
            return
        }
        window.makeFirstResponder(self)
    }
}
