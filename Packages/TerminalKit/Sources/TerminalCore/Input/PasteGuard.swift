import Foundation

/// The checks before a paste is sent (brief T11 A8, TE-IN-11, DECISIONS 2026-11-04 Q11). Pure.
///
/// Line breaks are LF, CR, CR LF (one break), U+2028 LINE SEPARATOR and U+2029 PARAGRAPH SEPARATOR.
public enum PasteGuard {
    private static let lineFeed = Unicode.Scalar(InputByte.lineFeed)
    private static let carriageReturn = Unicode.Scalar(InputByte.carriageReturn)
    private static let lineSeparator: Unicode.Scalar = "\u{2028}"
    private static let paragraphSeparator: Unicode.Scalar = "\u{2029}"

    /// True when the user must confirm the paste first: bracketed paste is off and the text holds a line break.
    /// [design choice] A single line with a trailing line break is asked too: the break alone runs the command.
    public static func needsConfirmation(text: String, bracketed: Bool) -> Bool {
        !bracketed && lineBreakCount(of: text) > 0
    }

    /// The number of lines the confirmation names: 0 for empty text, else the line breaks plus one, not counting a
    /// last line that is empty (`"a\nb"` and `"a\nb\n"` are 2 lines, `"a\n"` is 1).
    public static func lineCount(of text: String) -> Int {
        guard let last = text.unicodeScalars.last else {
            return 0
        }
        let breaks = lineBreakCount(of: text)
        return isLineBreak(last) ? breaks : breaks + 1
    }

    /// True when a paste of `encodedByteCount` bytes (after `PasteEncoder`) is over `TerminalLimits.maxPasteBytes`;
    /// such a paste is refused whole, never truncated.
    public static func isTooLarge(encodedByteCount: Int) -> Bool {
        encodedByteCount > TerminalLimits.maxPasteBytes
    }

    /// Line breaks in `text`, a CR LF pair counting once.
    static func lineBreakCount(of text: String) -> Int {
        var count = 0
        var previousWasCarriageReturn = false
        for scalar in text.unicodeScalars {
            if isLineBreak(scalar), !(scalar == lineFeed && previousWasCarriageReturn) {
                count += 1
            }
            previousWasCarriageReturn = scalar == carriageReturn
        }
        return count
    }

    private static func isLineBreak(_ scalar: Unicode.Scalar) -> Bool {
        scalar == lineFeed || scalar == carriageReturn || scalar == lineSeparator || scalar == paragraphSeparator
    }
}
