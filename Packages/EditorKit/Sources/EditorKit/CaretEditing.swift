import Foundation

/// Pure multi-caret edits (`CaretEdit`): typing, Return, Tab, Shift-Tab, Delete, Forward Delete and paste on every
/// caret
/// of a `CaretSet`. Each caret's selection is replaced; later carets move by what the earlier replacements added or
/// removed.
enum CaretEditing {
    /// `strings[i]` replaces caret `i`'s selection (`strings.count == carets.count`); each caret ends empty after its
    /// text.
    static func insert(_ strings: [String], at carets: CaretSet) -> CaretEdit {
        var shift = 0
        var replacements: [TextReplacement] = []
        var after: [Caret] = []
        for (caret, string) in zip(carets.carets, strings) {
            let replacement = TextReplacement(range: caret.range, replacement: string)
            replacements.append(replacement)
            shift += replacement.replacementLength - caret.range.length
            after.append(Caret(at: caret.end + shift))
        }
        return CaretEdit(replacements: replacements, carets: CaretSet(after, primary: carets.primaryIndex))
    }

    /// Typing `string` at every caret.
    static func insert(_ string: String, at carets: CaretSet) -> CaretEdit {
        insert(Array(repeating: string, count: carets.count), at: carets)
    }

    /// Return at every caret: a line break and the caret line's leading whitespace.
    static func newline(at carets: CaretSet, in text: NSString) -> CaretEdit {
        insert(
            carets.carets.map { "\n" + LineIndenter.leadingWhitespace(of: linePrefix(before: $0.start, in: text)) },
            at: carets
        )
    }

    /// Tab at every caret: a tab, or spaces to the caret column's next tab stop (as Tab with one caret).
    static func tab(at carets: CaretSet, in text: NSString, tabWidth: Int, usesSpaces: Bool) -> CaretEdit {
        insert(carets.carets.map { caret in
            let column = LineIndenter.column(after: linePrefix(before: caret.start, in: text), tabWidth: tabWidth)
            return LineIndenter.tabInsertion(atColumn: column, tabWidth: tabWidth, usesSpaces: usesSpaces)
        }, at: carets)
    }

    /// Delete (`forward == false`) or Forward Delete at every caret: a selection is deleted, an empty caret deletes the
    /// character before (after) it. `nil` when nothing is deleted (every caret at the text's edge).
    static func delete(at carets: CaretSet, in text: NSString, forward: Bool) -> CaretEdit? {
        let ranges = carets.carets.compactMap { caret -> NSRange? in
            if !caret.isEmpty {
                return caret.range
            }
            if forward {
                return caret.head < text.length ? text.rangeOfComposedCharacterSequence(at: caret.head) : nil
            }
            return caret.head > 0 ? text.rangeOfComposedCharacterSequence(at: caret.head - 1) : nil
        }
        return deleting(ranges, carets: carets.map { Caret(at: $0.start) })
    }

    /// Shift-Tab: one indentation level (a tab, or up to `tabWidth` spaces) removed from every line a caret touches.
    static func outdent(at carets: CaretSet, in text: NSString, tabWidth: Int) -> CaretEdit? {
        var lineStarts: [Int] = []
        for caret in carets.carets {
            var start = lineStart(of: caret.start, in: text)
            while start <= caret.end, start <= text.length {
                if lineStarts.last != start {
                    lineStarts.append(start)
                }
                let next = text.range(of: "\n", options: .literal, range: NSRange(
                    location: start,
                    length: text.length - start
                ))
                guard next.location != NSNotFound, NSMaxRange(next) < caret.end else {
                    break
                }
                start = NSMaxRange(next)
            }
        }
        let ranges = lineStarts.compactMap { start in
            let removed = outdentLength(atLineStart: start, in: text, tabWidth: tabWidth)
            return removed > 0 ? NSRange(location: start, length: removed) : nil
        }
        return deleting(ranges, carets: carets)
    }

    /// The deletion of `ranges` (any order; overlapping ones merged) with `carets` moved through it; `nil` when
    /// `ranges` is empty.
    static func deleting(_ ranges: [NSRange], carets: CaretSet) -> CaretEdit? {
        var merged: [NSRange] = []
        for range in ranges.sorted(by: { $0.location < $1.location }) where range.length > 0 {
            if let last = merged.last, range.location <= NSMaxRange(last) {
                merged[merged.count - 1] = NSUnionRange(last, range)
            } else {
                merged.append(range)
            }
        }
        guard !merged.isEmpty else {
            return nil
        }
        let replacements = merged.map { TextReplacement(range: $0, replacement: "") }
        let moved = carets.map { caret in
            Caret(anchor: offset(caret.anchor, through: replacements), head: offset(caret.head, through: replacements))
        }
        return CaretEdit(replacements: replacements, carets: moved)
    }

    /// Where `offset` is after `replacements` (ascending, not overlapping): moved by the replacements before it, at the
    /// end of an insertion made at it, and inside a replaced range clamped to the replacement.
    static func offset(_ offset: Int, through replacements: [TextReplacement]) -> Int {
        var shift = 0
        for replacement in replacements {
            let range = replacement.range
            if offset < range.location {
                break
            }
            if offset == range.location, range.length == 0 {
                shift += replacement.replacementLength
            } else if offset >= NSMaxRange(range) {
                shift += replacement.replacementLength - range.length
            } else {
                return range.location + shift + min(offset - range.location, replacement.replacementLength)
            }
        }
        return offset + shift
    }

    /// The start of the `\n`-separated line holding `offset`.
    static func lineStart(of offset: Int, in text: NSString) -> Int {
        let before = text.range(of: "\n", options: [.literal, .backwards], range: NSRange(location: 0, length: offset))
        return before.location == NSNotFound ? 0 : NSMaxRange(before)
    }

    /// The text of `offset`'s line before it.
    static func linePrefix(before offset: Int, in text: NSString) -> String {
        let start = lineStart(of: offset, in: text)
        return text.substring(with: NSRange(location: start, length: offset - start))
    }

    /// How many units Shift-Tab removes at the line starting at `start`: a tab, or up to `tabWidth` spaces.
    private static func outdentLength(atLineStart start: Int, in text: NSString, tabWidth: Int) -> Int {
        guard start < text.length else {
            return 0
        }
        if text.character(at: start) == CodeUnit.tab {
            return 1
        }
        var count = 0
        while count < max(1, tabWidth), start + count < text.length,
              text.character(at: start + count) == CodeUnit.space
        {
            count += 1
        }
        return count
    }
}
