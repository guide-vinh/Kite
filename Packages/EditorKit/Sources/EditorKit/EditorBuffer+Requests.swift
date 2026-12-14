import Foundation

/// Requests for the editor that shows a buffer: select (and scroll to) a range, or take keyboard focus. The editor
/// showing the buffer applies a request at once; otherwise the next editor to show the buffer applies it (a tab not
/// on screen yet, a restored tab loaded on activation).
public extension EditorBuffer {
    /// Selects `range` (UTF-16, clamped to the text) and scrolls it into view; it replaces the stored view state.
    func requestSelection(_ range: NSRange) {
        pendingSelection = range
        observer?.bufferDidRequestViewChange(self)
    }

    /// Makes the editor showing this buffer the window's first responder (now, or once it is in a window).
    func requestFocus() {
        isFocusRequested = true
        observer?.bufferDidRequestViewChange(self)
    }

    /// Drops a focus request not applied yet: the keyboard was asked for elsewhere since, so this editor must not take
    /// it when it reaches a window later.
    func withdrawFocusRequest() {
        isFocusRequested = false
    }

    /// Go to Line: puts the caret at the 1-based `line` and `column` (characters; a line past the last is the last
    /// line, a column past the line's end is its end), scrolls it into view and gives the editor keyboard focus.
    func goTo(line: Int, column: Int = 1) {
        requestSelection(range(line: line, column: column))
        requestFocus()
    }

    /// Applies a line action to the selection of the editor showing this buffer, as one undo step. Returns `false`
    /// when nothing changed: no editor shows the buffer, the action does nothing there (first or last line, a
    /// language without line comments), or the editor is read-only.
    @discardableResult
    func perform(_ action: EditorLineAction) -> Bool {
        observer?.buffer(self, perform: action) ?? false
    }

    /// Select Next Occurrence in the editor showing this buffer: with no selection, each caret selects its word; with
    /// one, the next occurrence of the primary selection's text (case-sensitive, wrapping around, skipping ones already
    /// selected) is added as another selection and scrolled into view. Returns `false` when nothing changed (no editor
    /// shows the buffer, no word at the caret, no occurrence left).
    @discardableResult
    func selectNextOccurrence() -> Bool {
        observer?.bufferDidRequestNextOccurrence(self) ?? false
    }

    /// The UTF-16 range for a 1-based `line` and `column` and a `length`, the column and length counted in
    /// characters (grapheme clusters); clamped to the text and to the line (see `TextPosition`).
    func range(line: Int, column: Int, length: Int = 0) -> NSRange {
        TextPosition.range(line: line, column: column, length: length, in: storage.mutableString, index: lineIndex)
    }
}
