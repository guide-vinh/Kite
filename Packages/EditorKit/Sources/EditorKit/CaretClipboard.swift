import Foundation

/// Copy, cut and paste with several carets (pure).
enum CaretClipboard {
    /// The selected texts joined with line breaks (Copy), or `nil` when every caret is empty.
    static func copiedText(of carets: CaretSet, in text: NSString) -> String? {
        let pieces = carets.ranges.filter { $0.length > 0 }.map(text.substring(with:))
        return pieces.isEmpty ? nil : pieces.joined(separator: "\n")
    }

    /// What each caret gets from `clipboard`: one line each when it has exactly as many lines as there are carets
    /// (one final line break ignored), otherwise the whole text at every caret.
    static func pieces(of clipboard: String, caretCount: Int) -> [String] {
        let body = clipboard.hasSuffix("\n") ? String(clipboard.dropLast()) : clipboard
        let lines = body.components(separatedBy: "\n")
        guard caretCount > 1, lines.count == caretCount else {
            return Array(repeating: clipboard, count: caretCount)
        }
        return lines
    }

    /// Cut: the selections deleted, as one edit; `nil` when every caret is empty.
    static func cut(_ carets: CaretSet) -> CaretEdit? {
        CaretEditing.deleting(carets.ranges, carets: carets.map { Caret(at: $0.start) })
    }
}
