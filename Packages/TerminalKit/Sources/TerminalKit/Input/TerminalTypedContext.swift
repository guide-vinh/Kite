import Foundation

/// The text typed since the last key that was not text (BASICS3 T21): what an input method may read back through
/// `attributedString()` and `attributedSubstring(forProposedRange:actualRange:)`. Apple's Vietnamese Telex reads the
/// document (`attributedString()`, hosted probe run 48484257546) and replaces the word before the insertion point
/// (`insertText` with a `replacementRange`); a client without `attributedString()` gets the raw keys ("tieengs"
/// instead of "tiếng"). The terminal cannot read its own line, so it offers only what it sent itself.
struct TerminalTypedContext: Equatable {
    /// The most UTF-16 units kept; older ones are dropped (an input method looks back one word or syllable).
    static let maximumUnits = 64

    private(set) var text = ""

    /// `committed` was sent as typed text.
    mutating func append(_ committed: String) {
        text += committed
        let units = text.utf16.count
        if units > Self.maximumUnits {
            text = String(text.utf16.dropFirst(units - Self.maximumUnits)) ?? ""
        }
    }

    /// A Backspace was sent: the last character is gone.
    mutating func deleteBackward() {
        _ = text.popLast()
    }

    /// A key that is not text (Return, an arrow, a control key) or a paste: the program's line is unknown now.
    mutating func forget() {
        text = ""
    }

    /// The whole document as far as it is known, for text ending at `insertion`: spaces (a word boundary to an input
    /// method) stand for what was sent before the typed text.
    func document(endingAt insertion: Int) -> String {
        String(repeating: " ", count: max(0, insertion - text.utf16.count)) + text
    }

    /// The known part of `range`, for text ending at `insertion` (UTF-16 offsets); nil when `range` holds none of it.
    func substring(for range: NSRange, endingAt insertion: Int) -> (text: String, range: NSRange)? {
        let known = NSRange(location: insertion - text.utf16.count, length: text.utf16.count)
        guard range.location != NSNotFound, let overlap = known.intersection(range), overlap.length > 0 else {
            return nil
        }
        let units = Array(text.utf16)
        let start = overlap.location - known.location
        let part = String(decoding: units[start ..< start + overlap.length], as: UTF16.self)
        return (part, overlap)
    }
}
