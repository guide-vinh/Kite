import AppKit

/// Tab, Shift-Tab and Return: tab vs spaces, block indent/outdent as one undo step, auto-indent.
extension EditorTextView {
    /// `true` when the selection covers more than one line (a selection ending at a line start excludes that line).
    var selectionSpansLines: Bool {
        let selection = selectedRange()
        guard selection.length > 0, let text = textStorage?.mutableString else {
            return false
        }
        return text.range(of: "\n", options: .literal, range: trimmedSelection(selection)).location != NSNotFound
    }

    func insertTabAtCaret() {
        let selection = selectedRange()
        let prefix = linePrefix(before: selection.location)
        let column = LineIndenter.column(after: prefix, tabWidth: tabWidth)
        let insertion = LineIndenter.tabInsertion(
            atColumn: column,
            tabWidth: tabWidth,
            usesSpaces: insertsSpacesForTab
        )
        insertText(insertion, replacementRange: selection)
    }

    func insertNewlineKeepingIndentation() {
        let selection = selectedRange()
        let indentation = LineIndenter.leadingWhitespace(of: linePrefix(before: selection.location))
        insertText("\n" + indentation, replacementRange: selection)
    }

    func indentSelectedLines() {
        let unit = LineIndenter.indentUnit(tabWidth: tabWidth, usesSpaces: insertsSpacesForTab)
        replaceSelectedLines { LineIndenter.indent($0, unit: unit) }
    }

    func outdentSelectedLines() {
        let width = tabWidth
        replaceSelectedLines { LineIndenter.outdent($0, tabWidth: width) }
    }

    /// Replaces the whole lines under the selection with `transform(lines)` as ONE undoable change, then selects
    /// the transformed lines (without their final line break) so the key can be repeated.
    private func replaceSelectedLines(_ transform: (String) -> String) {
        guard let storage = textStorage else {
            return
        }
        let text = storage.mutableString
        let lineRange = Self.lineRange(for: trimmedSelection(selectedRange()), in: text)
        let old = text.substring(with: lineRange)
        let new = transform(old)
        guard new != old, shouldChangeText(in: lineRange, replacementString: new) else {
            return
        }
        breakUndoCoalescing()
        storage.replaceCharacters(in: lineRange, with: new)
        didChangeText()
        let newLength = (new as NSString).length
        let trailingBreak = new.hasSuffix("\n") ? 1 : 0
        setSelectedRange(NSRange(location: lineRange.location, length: max(0, newLength - trailingBreak)))
    }

    /// The selection without a final line break, so a selection ending at column 0 does not include that line.
    private func trimmedSelection(_ selection: NSRange) -> NSRange {
        guard selection.length > 0, let text = textStorage?.mutableString else {
            return selection
        }
        let last = NSMaxRange(selection) - 1
        let endsAfterBreak = text.character(at: last) == CodeUnit.lineFeed
        return endsAfterBreak ? NSRange(location: selection.location, length: selection.length - 1) : selection
    }

    /// The text of the caret's line before `offset`.
    private func linePrefix(before offset: Int) -> String {
        guard let text = textStorage?.mutableString else {
            return ""
        }
        let lineStart = Self.lineRange(for: NSRange(location: offset, length: 0), in: text).location
        return text.substring(with: NSRange(location: lineStart, length: offset - lineStart))
    }

    /// The whole `\n`-separated lines touching `range`, including the last one's `\n`. Unlike
    /// `NSString.lineRange(for:)`, a lone `\r` (mixed-ending file) is not a line break, matching `LineIndex`.
    static func lineRange(for range: NSRange, in text: NSString) -> NSRange {
        let before = text.range(
            of: "\n",
            options: [.literal, .backwards],
            range: NSRange(location: 0, length: range.location)
        )
        let start = before.location == NSNotFound ? 0 : NSMaxRange(before)
        let searchStart = NSMaxRange(range)
        let after = text.range(
            of: "\n",
            options: .literal,
            range: NSRange(location: searchStart, length: text.length - searchStart)
        )
        let end = after.location == NSNotFound ? text.length : NSMaxRange(after)
        return NSRange(location: start, length: end - start)
    }
}
