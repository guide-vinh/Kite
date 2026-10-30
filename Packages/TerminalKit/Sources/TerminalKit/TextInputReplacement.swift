import Foundation

/// Maps an `NSTextInputClient` `replacementRange` onto shell edits. A terminal cannot edit text in place; it can
/// only send Backspace for characters just before the cursor. So a replacement is honoured only when it is a
/// non-empty range that ends exactly at the insertion point (Press-and-Hold's accent menu replacing the letter it
/// just typed); anything else keeps SwiftTerm's behaviour (the range is ignored, the text is inserted).
enum TextInputReplacement {
    /// The most characters one replacement may delete; longer ranges are ignored as implausible.
    static let maximumDeletedCharacters = 16

    /// - Parameters:
    ///   - replacement: the range the input method wants replaced (`NSNotFound` location = none).
    ///   - selection: the view's `selectedRange()`; a zero-length range is the insertion point.
    ///   - hasMarkedText: whether composition is in progress (then the range refers to the marked text, which was
    ///     never sent to the program).
    /// - Returns: how many Backspaces to send before the replacement text.
    static func backspaceCount(replacement: NSRange, selection: NSRange, hasMarkedText: Bool) -> Int {
        guard !hasMarkedText,
              replacement.location != NSNotFound,
              selection.location != NSNotFound,
              selection.length == 0,
              replacement.length > 0,
              replacement.length <= maximumDeletedCharacters,
              NSMaxRange(replacement) == selection.location
        else {
            return 0
        }
        return replacement.length
    }
}
