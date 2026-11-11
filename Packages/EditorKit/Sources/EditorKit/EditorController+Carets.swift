import AppKit

/// Select Next Occurrence on this editor's carets (`EditorBuffer.selectNextOccurrence()`, `OccurrenceSelector`).
extension EditorController {
    /// Selects the word at the caret, or adds the next occurrence of the primary selection as a new selection and
    /// scrolls it into view; `false` when nothing changed. Works in read-only editors too (it only selects).
    func selectNextOccurrence() -> Bool {
        let carets = textView.caretSet
        guard let next = OccurrenceSelector.selectNext(in: buffer.storage.mutableString, carets: carets) else {
            return false
        }
        textView.setCarets(next)
        return true
    }
}
