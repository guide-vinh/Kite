import Foundation

/// One physical line of a terminal's normal buffer as plain text, for the scrollback restore (brief 49 Peer 5,
/// FR-TERM-25): its characters (a wide character or cluster once, wide tails and wrap padding left out) and whether
/// autowrap continued it on the next line.
///
/// A line that ends with a hard break has its trailing blanks removed here; a soft-wrapped line keeps them, because
/// they are part of the text that continues on the next line (as copy does, `TerminalSelectionText`).
public struct TerminalPlainTextLine: Sendable, Equatable {
    public let text: String
    public let isSoftWrapped: Bool

    public init(text: String, isSoftWrapped: Bool) {
        self.text = isSoftWrapped ? text : Self.trimmingTrailingBlanks(text)
        self.isSoftWrapped = isSoftWrapped
    }

    /// `text` without the blanks at its end.
    static func trimmingTrailingBlanks(_ text: String) -> String {
        var scalars = text.unicodeScalars[...]
        while scalars.last == TerminalCell.blankScalar {
            scalars = scalars.dropLast()
        }
        return String(String.UnicodeScalarView(scalars))
    }
}
