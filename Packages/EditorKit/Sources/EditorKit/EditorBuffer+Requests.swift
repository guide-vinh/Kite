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

    /// The UTF-16 range for a 1-based `line` and `column` and a `length`, the column and length counted in
    /// characters (grapheme clusters); clamped to the text and to the line (see `TextPosition`).
    func range(line: Int, column: Int, length: Int = 0) -> NSRange {
        TextPosition.range(line: line, column: column, length: length, in: storage.mutableString, index: lineIndex)
    }
}
