/// Which code font sizes View > Bigger / Smaller / Actual Size change (brief 42 B): the key project window's keyboard
/// focus decides. The terminal focused: only the terminal size; an editor focused: only the editor size; anything
/// else (Files, Changes, a popup, the Settings or Welcome window, no window): both, as before step 42.
enum CodeFontZoomTarget: Equatable, Sendable, CaseIterable {
    case terminal
    case editor
    case both

    /// The target for the key window's focus. The terminal wins if both report focus (only one view can be first
    /// responder, so both at once is a stale report; the terminal's is kept per tab and cleared on close).
    static func forFocus(terminalFocused: Bool, editorFocused: Bool) -> CodeFontZoomTarget {
        if terminalFocused {
            return .terminal
        }
        return editorFocused ? .editor : .both
    }

    /// Whether this target changes the editor size.
    var includesEditor: Bool {
        self != .terminal
    }

    /// Whether this target changes the terminal size.
    var includesTerminal: Bool {
        self != .editor
    }
}
