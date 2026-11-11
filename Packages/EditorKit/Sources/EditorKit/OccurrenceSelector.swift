import Foundation

/// Select Next Occurrence (pure): with no selection, each caret selects the word it is in or next to; with a
/// selection, the next occurrence of the primary selection's text (case-sensitive, literal, wrapping around the end,
/// skipping text a caret already holds) is added as the new primary selection.
enum OccurrenceSelector {
    /// The carets after one Select Next Occurrence, or `nil` when nothing changes (no word at any caret, no
    /// occurrence left).
    static func selectNext(in text: NSString, carets: CaretSet) -> CaretSet? {
        let primary = carets.primary
        guard !primary.isEmpty else {
            return selectWords(in: text, carets: carets)
        }
        let needle = text.substring(with: primary.range)
        guard let found = nextOccurrence(of: needle, in: text, after: primary.end, skipping: carets.ranges) else {
            return nil
        }
        return carets.adding(Caret(range: found))
    }

    /// The identifier-like word (letters, digits, `_`, any non-ASCII unit) around `offset`, or `nil` outside a word.
    static func wordRange(at offset: Int, in text: NSString) -> NSRange? {
        var start = min(max(offset, 0), text.length)
        var end = start
        while start > 0, CodeUnit.isIdentifierPart(text.character(at: start - 1)) {
            start -= 1
        }
        while end < text.length, CodeUnit.isIdentifierPart(text.character(at: end)) {
            end += 1
        }
        return end > start ? NSRange(location: start, length: end - start) : nil
    }

    /// Every empty caret selects its word; `nil` when no caret is in a word.
    private static func selectWords(in text: NSString, carets: CaretSet) -> CaretSet? {
        var changed = false
        let selected = carets.map { caret in
            guard caret.isEmpty, let word = wordRange(at: caret.head, in: text) else {
                return caret
            }
            changed = true
            return Caret(range: word)
        }
        return changed ? selected : nil
    }

    /// The first occurrence of `needle` starting at or after `offset`, then from the text's start, that overlaps none
    /// of `taken`; `nil` when every occurrence is taken.
    private static func nextOccurrence(
        of needle: String,
        in text: NSString,
        after offset: Int,
        skipping taken: [NSRange]
    ) -> NSRange? {
        var from = offset
        var wrapped = false
        while true {
            let found = text.range(
                of: needle,
                options: .literal,
                range: NSRange(location: from, length: text.length - from)
            )
            if found.location == NSNotFound {
                guard !wrapped else {
                    return nil
                }
                wrapped = true
                from = 0
                continue
            }
            if wrapped, found.location >= offset {
                return nil
            }
            if !taken.contains(where: { NSIntersectionRange($0, found).length > 0 }) {
                return found
            }
            from = found.location + 1
        }
    }
}
