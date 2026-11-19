import Foundation

/// What a `TerminalSelectionSnapshot` check found (brief KE-A fix round 1). A view clears a `.removed` selection at
/// once; a `.textChanged` one only when the text still differs a moment later, because a program that does not use
/// synchronized output can have a frame's erase and its rewrite land in two reads.
public enum TerminalSelectionVerdict: Sendable, Equatable {
    /// Every line read again has the same selected text.
    case kept
    /// A selected line read again has other text.
    case textChanged
    /// The screen changed size or kind, the selection's first line left the buffer, or the scrollback was cleared
    /// under it: its line numbers no longer mean its text.
    case removed
}
