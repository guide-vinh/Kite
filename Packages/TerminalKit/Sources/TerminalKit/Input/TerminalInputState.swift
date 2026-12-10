import AppKit

/// The view-local text input state of `TerminalGridView` (ADR 0031 D7). Main-thread only (held by the view).
struct TerminalInputState {
    /// The input method's uncommitted text; empty when there is none. Never sent until committed.
    var markedText = ""
    /// The selection inside `markedText`, in UTF-16 units, as the input method gave it.
    var markedSelection = NSRange(location: 0, length: 0)
    /// A view-local insertion point in UTF-16 units [design choice, Lead]: + the length of each committed text,
    /// − 1 per Backspace the view sends, never below 0. `selectedRange()` and `markedRange()` count from it, so a
    /// Press-and-Hold `replacementRange` ends exactly at the reported selection before the shell's echo arrives.
    var insertionOffset = 0
    /// The key event `keyDown` is handing to `interpretKeyEvents`, so `doCommand(by:)` encodes the real key with
    /// its modifiers. nil outside `keyDown`.
    var currentKeyEvent: NSEvent?
    /// The focus state last reported (TE-IN-13); the view starts unfocused.
    var isFocused = false
    /// The text typed since the last key that was not text, ending at `insertionOffset` (BASICS3 T21).
    var typed = TerminalTypedContext()

    var hasMarkedText: Bool {
        !markedText.isEmpty
    }

    /// Moves the insertion point back one Backspace, never below 0.
    mutating func noteBackspace() {
        insertionOffset = max(0, insertionOffset - 1)
        typed.deleteBackward()
    }

    /// A key that is not text, or a paste: what was typed is forgotten and, unless composing, the insertion point
    /// starts again at 0, so the document an input method reads (`TerminalTypedContext.document`) stays short.
    mutating func forgetTyped() {
        typed.forget()
        if !hasMarkedText {
            insertionOffset = 0
        }
    }

    /// `text` was sent as typed text: the insertion point moves past it.
    mutating func noteCommitted(_ text: String) {
        insertionOffset += text.utf16.count
        typed.append(text)
    }
}
