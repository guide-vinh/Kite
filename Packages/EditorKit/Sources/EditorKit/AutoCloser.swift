import Foundation

/// Decides auto-close for one typed character.
///
/// - Typing a closer right before an auto-inserted closer (`autoClosed`) types over it.
/// - Typing an opener (`AutoClosePairs`) with a selection wraps the selection and keeps it selected.
/// - Without a selection it inserts the pair and puts the caret between, when the next character allows it (the end
///   of the line, whitespace or one of `closesBefore`); a quote also needs no word character or the same quote
///   right before it (`don't`, a third `"`).
/// - Never inside a string or a comment (`role`, from the tokenizer), where the character is typed as is. `role` is
///   asked only for a character that would otherwise be paired or wrap the selection (it tokenizes the line).
enum AutoCloser {
    /// Characters before which an opener is closed (VS Code's default set).
    static let closesBefore: Set<UInt16> = Set(";:.,=}])>".utf16)

    static func edit(
        typing typed: String,
        in text: NSString,
        selection: NSRange,
        pairs: AutoClosePairs,
        autoClosed: [Int],
        role: () -> SyntaxTokenRole?
    ) -> AutoCloseEdit? {
        guard typed.utf16.count == 1, let unit = typed.utf16.first else {
            return nil
        }
        let caret = selection.location
        if selection.length == 0, pairs.isCloser(unit), caret < text.length, text.character(at: caret) == unit,
           autoClosed.contains(caret)
        {
            return .typeOver(caret: caret + 1)
        }
        guard let closer = pairs.closer(of: unit) else {
            return nil
        }
        let opener = String(utf16CodeUnits: [unit], count: 1)
        let closing = String(utf16CodeUnits: [closer], count: 1)
        if selection.length > 0 {
            guard allowsPairs(in: role()) else {
                return nil
            }
            let selected = text.substring(with: selection)
            let wrapped = LineEdit(
                range: selection,
                replacement: opener + selected + closing,
                selection: NSRange(location: caret + 1, length: selection.length)
            )
            return .insert(wrapped, closerOffset: nil)
        }
        guard allowsPair(of: unit, at: caret, in: text), allowsPairs(in: role()) else {
            return nil
        }
        let pair = LineEdit(
            range: selection,
            replacement: opener + closing,
            selection: NSRange(location: caret + 1, length: 0)
        )
        return .insert(pair, closerOffset: caret + 1)
    }

    private static func allowsPairs(in role: SyntaxTokenRole?) -> Bool {
        role != .string && role != .comment
    }

    private static func allowsPair(of unit: UInt16, at caret: Int, in text: NSString) -> Bool {
        let next = caret < text.length ? text.character(at: caret) : nil
        if let next, !CodeUnit.isWhitespace(next), !closesBefore.contains(next) {
            return false
        }
        guard AutoClosePairs.isQuote(unit), caret > 0 else {
            return true
        }
        let previous = text.character(at: caret - 1)
        return !CodeUnit.isIdentifierPart(previous) && previous != unit
    }
}
