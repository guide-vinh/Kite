import AppKit

/// Auto-close of brackets and quotes (`AutoCloser`): the pair, the wrapped selection, typing over an auto-inserted
/// closer and Backspace between an empty auto-inserted pair. Each insertion is one undo step.
extension EditorTextView {
    /// Applies auto-close to `typed`; `false` when the character is to be typed as usual.
    func insertAutoClosing(_ typed: String) -> Bool {
        guard let pairs = autoClosePairs, let text = textStorage?.mutableString, selectedRanges.count == 1 else {
            return false
        }
        let selection = selectedRange()
        let decision = AutoCloser.edit(
            typing: typed,
            in: text,
            selection: selection,
            pairs: pairs,
            autoClosed: autoClosedOffsets,
            role: { [roleAtInsertion] in roleAtInsertion?(selection.location) }
        )
        switch decision {
        case nil:
            return false
        case let .typeOver(caret):
            autoClosedOffsets.removeAll { $0 == caret - 1 }
            setSelectedRange(NSRange(location: caret, length: 0))
            return true
        case let .insert(edit, closerOffset):
            guard apply(edit) else {
                return false
            }
            if let closerOffset {
                autoClosedOffsets.append(closerOffset)
            }
            return true
        }
    }

    /// Backspace with the caret between an opener and the closer auto-close inserted for it deletes both, as one
    /// undo step; `false` otherwise.
    func deleteAutoClosedPair() -> Bool {
        let selection = selectedRange()
        guard let pairs = autoClosePairs, let text = textStorage?.mutableString, selectedRanges.count == 1,
              selection.length == 0, selection.location > 0, selection.location < text.length,
              autoClosedOffsets.contains(selection.location),
              pairs.closer(of: text.character(at: selection.location - 1)) == text.character(at: selection.location)
        else {
            return false
        }
        let pair = NSRange(location: selection.location - 1, length: 2)
        return apply(LineEdit(range: pair, replacement: "", selection: NSRange(location: pair.location, length: 0)))
    }

    /// Keeps the remembered closers on their characters across an edit of `range` (closers inside it are dropped).
    func shiftAutoClosedOffsets(for range: NSRange, replacementLength: Int?) {
        guard !autoClosedOffsets.isEmpty else {
            return
        }
        let delta = (replacementLength ?? range.length) - range.length
        autoClosedOffsets = autoClosedOffsets.compactMap { offset in
            if offset < range.location {
                return offset
            }
            return offset >= NSMaxRange(range) ? offset + delta : nil
        }
    }

    /// Forgets the closers the caret has left: behind it, or on another line.
    func pruneAutoClosedOffsets() {
        guard !autoClosedOffsets.isEmpty, let text = textStorage?.mutableString else {
            return
        }
        let caret = selectedRange()
        autoClosedOffsets = autoClosedOffsets.filter { offset in
            guard caret.length == 0, offset >= caret.location, offset <= text.length else {
                return false
            }
            let between = NSRange(location: caret.location, length: offset - caret.location)
            return text.range(of: "\n", options: .literal, range: between).location == NSNotFound
        }
    }
}
