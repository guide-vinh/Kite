import AppKit
import CoreKit

/// The save clean-up (`SaveCleanup`) applied to the buffer itself, so the editor shows what is written: one undoable
/// edit (undo brings the whitespace back), the caret kept on its line.
public extension EditorBuffer {
    /// Cleans the text up as `options` say (`lineEnding`: how the file stores its breaks). Returns whether the text
    /// changed. Through the editor showing the buffer when there is one (its undo step, its caret; nothing changes in
    /// a read-only editor); otherwise the storage is edited directly with an undo action of its own.
    @discardableResult
    func applySaveCleanup(_ options: SaveCleanupOptions, lineEnding: LineEnding) -> Bool {
        guard !options.isEmpty else {
            return false
        }
        let old = Array(text.utf16)
        let new = Array(SaveCleanup.apply(to: text, options: options, lineEnding: lineEnding).utf16)
        guard old != new else {
            return false
        }
        let edit = Self.changedRange(from: old, to: new)
        if let view = attachedTextViews.first as? EditorTextView {
            guard view.isEditable else {
                return false // A read-only editor's text is never cleaned up.
            }
            let caret = caretKeepingLine(view.selectedRange().location, in: new)
            return view.apply(LineEdit(range: edit.range, replacement: edit.replacement, selection: caret))
        }
        replaceRegisteringUndo(edit.range, with: edit.replacement)
        return true
    }

    /// The smallest range of `old` to replace (and its replacement) to get `new`: their common prefix and suffix
    /// are kept.
    nonisolated static func changedRange(
        from old: [UInt16],
        to new: [UInt16]
    ) -> (range: NSRange, replacement: String) {
        var prefix = 0
        while prefix < old.count, prefix < new.count, old[prefix] == new[prefix] {
            prefix += 1
        }
        var suffix = 0
        while suffix < old.count - prefix, suffix < new.count - prefix,
              old[old.count - 1 - suffix] == new[new.count - 1 - suffix]
        {
            suffix += 1
        }
        let replacement = Array(new[prefix ..< new.count - suffix])
        return (
            NSRange(location: prefix, length: old.count - prefix - suffix),
            String(utf16CodeUnits: replacement, count: replacement.count)
        )
    }

    /// The caret at `location` moved to the same line of `new`, at the same column or the line's end.
    private func caretKeepingLine(_ location: Int, in new: [UInt16]) -> NSRange {
        let line = lineIndex.line(containing: location)
        let column = location - lineIndex.lineStart(line)
        let newText = String(utf16CodeUnits: new, count: new.count) as NSString
        let newIndex = LineIndex(text: newText)
        let range = newIndex.contentRange(ofLine: min(line, newIndex.lineCount - 1))
        return NSRange(location: range.location + min(column, range.length), length: 0)
    }

    /// Replaces `range` with `replacement` in the storage and registers the inverse edit with the undo manager.
    private func replaceRegisteringUndo(_ range: NSRange, with replacement: String) {
        let removed = storage.mutableString.substring(with: range)
        let inserted = NSRange(location: range.location, length: (replacement as NSString).length)
        storage.beginEditing()
        storage.replaceCharacters(in: range, with: replacement)
        storage.setAttributes(baseAttributes, range: inserted)
        storage.endEditing()
        undoManager.registerUndo(withTarget: self) { buffer in
            MainActor.assumeIsolated {
                buffer.replaceRegisteringUndo(inserted, with: removed)
            }
        }
    }
}
