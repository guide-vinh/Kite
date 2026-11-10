import Foundation

/// Finds the bracket pair at the caret (pure): `( )`, `[ ]` and `{ }`.
///
/// The caret is next to a bracket when the unit before it or the unit after it is one; the one before wins
/// [design choice: it is the bracket just typed, as in VS Code]. Only brackets in code count: `isCode(offset)` is
/// `false` inside strings and comments (from the tokenizer), and such brackets are neither matched nor counted while
/// scanning. The scan for the pair stops after `limit` units; a pair farther away, or an unbalanced bracket, gives
/// `nil`.
enum BracketMatcher {
    static func pair(
        in text: NSString,
        caret: Int,
        limit: Int,
        isCode: (Int) -> Bool
    ) -> BracketPair? {
        let candidates = [caret - 1, caret].filter { $0 >= 0 && $0 < text.length }
        for offset in candidates {
            let unit = text.character(at: offset)
            guard Self.kind(of: unit) != nil, isCode(offset) else {
                continue
            }
            if let pair = match(at: offset, in: text, limit: limit, isCode: isCode) {
                return pair
            }
        }
        return nil
    }

    /// The pair of the bracket at `offset`, scanning forward from an opener or backward from a closer.
    private static func match(at offset: Int, in text: NSString, limit: Int, isCode: (Int) -> Bool) -> BracketPair? {
        let unit = text.character(at: offset)
        guard let kind = kind(of: unit) else {
            return nil
        }
        let forward = unit == kind.open
        let step = forward ? 1 : -1
        let end = forward ? min(text.length, offset + 1 + limit) : max(-1, offset - 1 - limit)
        var depth = 0
        var index = offset + step
        while index != end {
            let current = text.character(at: index)
            if current == kind.open || current == kind.close, isCode(index) {
                let opensFurther = (current == kind.open) == forward
                if opensFurther {
                    depth += 1
                } else if depth == 0 {
                    return forward ? BracketPair(open: offset, close: index) : BracketPair(open: index, close: offset)
                } else {
                    depth -= 1
                }
            }
            index += step
        }
        return nil
    }

    /// The bracket kind `unit` opens or closes; `nil` for any other unit.
    static func kind(of unit: unichar) -> (open: unichar, close: unichar)? {
        switch unit {
        case CodeUnit.openParen, CodeUnit.closeParen: (CodeUnit.openParen, CodeUnit.closeParen)
        case CodeUnit.openBracket, CodeUnit.closeBracket: (CodeUnit.openBracket, CodeUnit.closeBracket)
        case CodeUnit.openBrace, CodeUnit.closeBrace: (CodeUnit.openBrace, CodeUnit.closeBrace)
        default: nil
        }
    }
}
