/// Folding requests for the editor that shows a buffer (step 44 item 5). Folds belong to the open document: they are
/// kept while it is open (also when its editor is rebuilt or another tab is shown) and never saved.
public extension EditorBuffer {
    /// Applies a folding command in the editor showing this buffer. Returns `false` when nothing changed (no editor
    /// shows the buffer, no region at the caret, nothing to fold or unfold).
    @discardableResult
    func performFold(_ action: EditorFoldAction) -> Bool {
        observer?.buffer(self, performFold: action) ?? false
    }

    /// Whether any region is folded.
    var hasFolds: Bool {
        !folds.isEmpty
    }
}
