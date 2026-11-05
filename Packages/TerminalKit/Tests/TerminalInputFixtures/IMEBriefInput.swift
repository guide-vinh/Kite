/// The kind of input round B must drive for a step-10 "Brief sequences" row.
public enum IMEBriefInput: Equatable, Sendable {
    /// Key events through `keyDown` / `interpretKeyEvents`, OpenKey-style.
    case steps([IMEStep])
    /// One `keyDown` with Shift held whose characters are `text`.
    case shiftedKey(String)
    /// `setMarkedText` with each marked string in turn, then `insertText(commit)`.
    case markedTextCommit(marked: [String], commit: String)
    /// `insertText` with an `NSAttributedString` of this string.
    case attributedInsert(String)
    /// Press-and-Hold: `insertText(typed)`, then `insertText(replacement)` with `replacementRange` {cursor − 1, 1}.
    case pressAndHold(typed: String, replacement: String)
}
