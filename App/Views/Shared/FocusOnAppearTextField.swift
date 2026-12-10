import AppKit
import SwiftUI

/// A text field that becomes the window's first responder as soon as it joins a window (the Quick Open card's field
/// takes the keyboard from the editor or the terminal when the card appears). It remembers the responder it took the
/// keyboard from, so a card that closes can give it back (`restorePreviousFocus()`). A field editor is never
/// remembered: a field editor only edits for a field, so giving it "back" would change nothing and the keyboard would
/// fall to the window when the card goes. Behind a field editor the field it edits is remembered, or, when that field
/// is another card's (one card replacing another), what that card remembered. The field edits with its own field
/// editor, which does no text checking (`QueryFieldEditor`).
final class FocusOnAppearTextField: NSTextField {
    /// What the ⌫ key types (`NSDeleteCharacter`).
    private static let deleteCharacter = String(utf16CodeUnits: [unichar(NSDeleteCharacter)], count: 1)

    /// ⌘↩ while the field has the keyboard; `true` when it was handled.
    var onCommandReturn: (@MainActor () -> Bool)?
    /// The card uses ⌘⌫ itself: the key goes to the field editor before any main-menu item (File > Move to Trash) can
    /// match it, so it can never act on what had the keyboard before the card.
    var claimsCommandDelete = false
    /// Whether the field's card is still presented (`PopupScrimBehavior.isActive`). A card dismissed before SwiftUI
    /// put its field in the window (open, then a click or a key at once, under load) still adds the field for its
    /// fade-out; that field must not take the keyboard from what the click or key gave it to (UX1 fix round).
    var mayTakeFocus: @MainActor () -> Bool = { true }
    /// The field took the keyboard (its field editor is set up and edits for it).
    var onTookFocus: (@MainActor () -> Void)?
    private weak var previousResponder: NSResponder?
    /// DIAGNOSTIC ONLY: trace this field's lifecycle (`RenameFocusTrace`).
    var traces = false

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if traces {
            RenameFocusTrace.log("field viewWillMove toWindow=\(newWindow != nil) editing=\(currentEditor() != nil)")
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func textDidEndEditing(_ notification: Notification) {
        if traces {
            RenameFocusTrace.log("field textDidEndEditing \(String(describing: notification.userInfo))")
        }
        super.textDidEndEditing(notification)
    }

    override class var cellClass: AnyClass? {
        get {
            FindPopupFieldCell.self
        }
        set {
            super.cellClass = newValue
        }
    }

    /// ⌘↩ is not a command of the field editor, so it arrives here, on its way to the menu.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let isReturn = event.charactersIgnoringModifiers == String(KeyEquivalent.return.character)
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if isReturn, modifiers == .command, onCommandReturn?() == true {
            return true
        }
        guard claimsCommandDelete, modifiers == .command,
              event.charactersIgnoringModifiers == Self.deleteCharacter,
              let editor = currentEditor() as? NSTextView, window?.firstResponder === editor
        else {
            return super.performKeyEquivalent(with: event)
        }
        editor.doCommand(by: #selector(NSResponder.deleteToBeginningOfLine(_:)))
        return true
    }

    /// Editing begins: the cell has just set its field editor up, text checking included, so it is turned off again.
    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became, let editor = currentEditor() as? NSTextView {
            QueryFieldEditor.turnOffTextChecking(in: editor)
        }
        if traces {
            RenameFocusTrace.log("field becomeFirstResponder -> \(became)", stack: false)
        }
        if became {
            onTookFocus?()
        }
        return became
    }

    override func viewDidMoveToWindow() {
        if traces, let window {
            RenameFocusTrace.watch(window)
        }
        if traces {
            RenameFocusTrace.log("field viewDidMoveToWindow inWindow=\(window != nil) hidden=\(isHiddenOrHasHiddenAncestor)")
        }
        super.viewDidMoveToWindow()
        if let cell = cell as? FindPopupFieldCell, cell.fieldEditor == nil {
            cell.fieldEditor = QueryFieldEditor.make()
        }
        takeFocusIfShown()
    }

    /// The card's project is shown again in its window (review A M1): the card is still open, so its field takes the
    /// keyboard back, not the part of the project behind the card.
    override func viewDidUnhide() {
        super.viewDidUnhide()
        takeFocusIfShown()
    }

    /// Takes the keyboard while the card is presented and the field is on screen: never inside a hidden project (its
    /// views stay in the window, invisible), whose keys would then go to a card nobody sees (review A M1). The first
    /// responder it takes the keyboard from is kept once, when the card appears: a project shown again must not
    /// replace it with the other project's view.
    private func takeFocusIfShown() {
        guard let window, !isHiddenOrHasHiddenAncestor, mayTakeFocus() else {
            return
        }
        let current = window.firstResponder
        let isEditing = currentEditor().map { $0 === current } ?? false
        guard current !== self, !isEditing else {
            return // It has the keyboard already: taking it again would select the typed text.
        }
        if previousResponder == nil {
            previousResponder = Self.responder(behind: current)
        }
        window.makeFirstResponder(self)
    }

    /// `responder` itself, unless it is a field editor: then the field it edits, or what that field remembered when
    /// it is a card's own field.
    private static func responder(behind responder: NSResponder?) -> NSResponder? {
        guard let editor = responder as? NSTextView, editor.isFieldEditor else {
            return responder
        }
        // The field being edited is the field editor's delegate (an NSTextField, typed only as the delegate protocol).
        let edited = editor.delegate as AnyObject?
        if let card = edited as? FocusOnAppearTextField {
            return card.previousResponder
        }
        return edited as? NSResponder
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
