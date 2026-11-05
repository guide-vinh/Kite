import AppKit

/// Applies a line action's replacement (`LineEdit`) the way typing does: through `shouldChangeText` /
/// `didChangeText`, so it is ONE undo step in the buffer's undo manager, marks the buffer dirty and reaches the syntax
/// highlighter like any other edit. A read-only editor changes nothing.
extension EditorTextView {
    @discardableResult
    func apply(_ edit: LineEdit) -> Bool {
        guard isEditable, let storage = textStorage,
              shouldChangeText(in: edit.range, replacementString: edit.replacement)
        else {
            return false
        }
        breakUndoCoalescing()
        storage.replaceCharacters(in: edit.range, with: edit.replacement)
        didChangeText()
        breakUndoCoalescing()
        setSelectedRange(edit.selection)
        scrollRangeToVisible(edit.selection)
        return true
    }
}
