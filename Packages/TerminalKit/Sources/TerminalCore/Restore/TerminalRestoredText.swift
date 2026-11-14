import Foundation

/// The bytes a restored tab is fed before its shell starts (brief 49 Peer 5, FR-TERM-25). Pure.
///
/// The saved text is plain text, but it comes from a file: before it reaches the emulator every control character
/// but the line feed is removed (C0 including ESC and CR, DEL, C1), so nothing in it can act as a sequence (no OSC 52
/// clipboard write, title, link, bell or shell integration mark). Each `\n` becomes `\r\n`. Then comes one dim
/// separator line (SGR 2, the label, SGR 0: our own constant bytes around a label that is sanitized too), after which
/// the shell's first prompt appears. Empty text gives no bytes at all (no separator either).
public enum TerminalRestoredText {
    private static let lineFeed: Unicode.Scalar = "\n"
    private static let delete: UInt32 = 0x7F
    private static let lastC0: UInt32 = 0x1F
    private static let c1: ClosedRange<UInt32> = 0x80 ... 0x9F
    private static let lineBreak: [UInt8] = Array("\r\n".utf8)
    /// SGR 2 (faint) and SGR 0 (reset).
    private static let dim: [UInt8] = Array("\u{1B}[2m".utf8)
    private static let reset: [UInt8] = Array("\u{1B}[0m".utf8)

    /// `text` without control characters; line feeds are kept when `keepsLineFeeds`.
    public static func sanitized(_ text: String, keepsLineFeeds: Bool = true) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if keepsLineFeeds, scalar == lineFeed {
                scalars.append(scalar)
            } else if !isControl(scalar) {
                scalars.append(scalar)
            }
        }
        return String(scalars)
    }

    /// What the emulator is fed: the sanitized `text` with `\r\n` line breaks, then the separator line with
    /// `separatorLabel`. Empty when `text` has nothing left after sanitizing.
    public static func bytes(of text: String, separatorLabel: String) -> [UInt8] {
        let clean = sanitized(text)
        guard !clean.isEmpty else {
            return []
        }
        var bytes: [UInt8] = []
        // Split by scalar, not by Character: a line feed followed by a combining mark is one Character.
        for line in clean.unicodeScalars.split(separator: lineFeed, omittingEmptySubsequences: false) {
            bytes += Array(String(String.UnicodeScalarView(line)).utf8)
            bytes += lineBreak
        }
        bytes += dim
        bytes += Array(sanitized(separatorLabel, keepsLineFeeds: false).utf8)
        bytes += reset
        bytes += lineBreak
        return bytes
    }

    /// C0 (U+0000–U+001F, so ESC, CR, BEL too), DEL and C1 (U+0080–U+009F).
    static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value <= lastC0 || scalar.value == delete || c1.contains(scalar.value)
    }
}
