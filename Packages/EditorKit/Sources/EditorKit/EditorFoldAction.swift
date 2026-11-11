/// A folding command of the editor (View menu), applied to the editor that shows a buffer
/// (`EditorBuffer.performFold(_:)`). Folding changes only what is shown, so it works in read-only editors too.
public enum EditorFoldAction: Sendable, CaseIterable {
    /// Folds the region whose header is the caret's line, else the innermost open region holding the caret.
    case fold
    /// Unfolds the folds whose header is the caret's line.
    case unfold
    /// Folds every region (nested ones too).
    case foldAll
    /// Unfolds every fold.
    case unfoldAll
}
