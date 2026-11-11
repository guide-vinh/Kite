import AppKit

/// The line actions on this editor's selection (`EditorBuffer.perform(_:)`), computed by `LineEditing` and applied
/// by the text view as one undoable edit.
extension EditorController {
    /// Applies `action`; `false` when it changes nothing (an edge, no comment marker, a read-only editor). With
    /// several carets it first returns to the primary one and acts on that caret's lines only [design choice].
    func perform(_ action: EditorLineAction) -> Bool {
        textView.collapseCarets()
        guard let edit = edit(for: action) else {
            return false
        }
        return textView.apply(edit)
    }

    private func edit(for action: EditorLineAction) -> LineEdit? {
        let text = buffer.storage.mutableString
        let selection = textView.selectedRange()
        switch action {
        case .toggleComment:
            guard let prefix = configuration.language.lineCommentPrefix else {
                return nil
            }
            return LineEditing.toggleComment(in: text, selection: selection, prefix: prefix)
        case .duplicate:
            return LineEditing.duplicate(in: text, selection: selection)
        case .deleteLine:
            return LineEditing.deleteLines(in: text, selection: selection)
        case .moveUp:
            return LineEditing.moveUp(in: text, selection: selection)
        case .moveDown:
            return LineEditing.moveDown(in: text, selection: selection)
        }
    }
}
