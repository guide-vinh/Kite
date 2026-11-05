/// A line action of the editor (Edit menu and the App's key commands), applied to the selection of the editor that
/// shows a buffer (`EditorBuffer.perform(_:)`) as one undoable text edit.
public enum EditorLineAction: Sendable, CaseIterable {
    /// Comments the lines the selection touches, or uncomments them when every non-blank one is commented
    /// (`SyntaxLanguage.lineCommentPrefix`; nothing happens for a language without one).
    case toggleComment
    /// Duplicates the selection after itself, or without a selection the caret's line below it.
    case duplicate
    /// Deletes the lines the selection touches.
    case deleteLine
    /// Moves the lines the selection touches one line up (nothing happens on the first line).
    case moveUp
    /// Moves the lines the selection touches one line down (nothing happens on the last line).
    case moveDown
}
