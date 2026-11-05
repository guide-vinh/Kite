import Foundation

/// The whole lines a selection touches, split into their texts. Pure.
///
/// Lines are separated by `\n`, as in `LineIndex`. A file whose first line break is `\r\n` is a CRLF file: its lines
/// are split and joined with `\r\n` (`lineBreak`), so a moved or duplicated line keeps the file's line ending. A
/// non-empty selection that ends right after a line break does not touch the next line (as for block indent).
struct LineBlock: Equatable {
    /// The lines' range in the text, including the last line's break when it has one.
    let range: NSRange
    /// Each line's text without its line break.
    let lines: [String]
    /// Whether the last line ends with a line break (`false` only for the text's last line).
    let endsWithBreak: Bool
    /// The text's line break: `\r\n` for a CRLF file, else `\n`.
    let lineBreak: String

    private static let lineFeed = "\n"
    private static let crlf = "\r\n"
    private static let carriageReturn = "\r"

    init(touching selection: NSRange, in text: NSString) {
        self.init(range: Self.wholeLines(touching: selection, in: text), in: text)
    }

    /// The block of exactly the lines in `range` (a range of whole lines). Split as `NSString` (UTF-16): a Swift
    /// `String` treats `\r\n` as one character, so it would not end with `\n`.
    init(range: NSRange, in text: NSString) {
        self.range = range
        lineBreak = Self.lineBreak(of: text)
        let content = text.substring(with: range) as NSString
        endsWithBreak = content.hasSuffix(Self.lineFeed)
        var parts = content.components(separatedBy: Self.lineFeed)
        if endsWithBreak {
            parts.removeLast()
        }
        if lineBreak == Self.crlf {
            parts = parts.map { part in
                let line = part as NSString
                return line.hasSuffix(Self.carriageReturn) ? line.substring(to: line.length - 1) : part
            }
        }
        lines = parts
    }

    /// The text of `lines` joined with the line break, with a final break when `trailingBreak` is set.
    func joined(_ lines: [String], trailingBreak: Bool) -> String {
        lines.joined(separator: lineBreak) + (trailingBreak ? lineBreak : "")
    }

    /// The UTF-16 length of the line break.
    var lineBreakLength: Int {
        lineBreak.utf16.count
    }

    /// The whole `\n`-separated lines touching `selection`, including the last one's `\n`.
    static func wholeLines(touching selection: NSRange, in text: NSString) -> NSRange {
        var trimmed = selection
        if trimmed.length > 0, text.character(at: NSMaxRange(trimmed) - 1) == CodeUnit.lineFeed {
            trimmed.length -= 1
        }
        let before = text.range(
            of: lineFeed, options: [.literal, .backwards], range: NSRange(location: 0, length: trimmed.location)
        )
        let start = before.location == NSNotFound ? 0 : NSMaxRange(before)
        let searchStart = NSMaxRange(trimmed)
        let after = text.range(
            of: lineFeed, options: .literal, range: NSRange(location: searchStart, length: text.length - searchStart)
        )
        let end = after.location == NSNotFound ? text.length : NSMaxRange(after)
        return NSRange(location: start, length: end - start)
    }

    /// `\r\n` when the text's first line break is `\r\n`, else `\n`.
    static func lineBreak(of text: NSString) -> String {
        let first = text.range(of: lineFeed, options: .literal)
        guard first.location != NSNotFound, first.location > 0,
              text.character(at: first.location - 1) == CodeUnit.carriageReturn
        else {
            return lineFeed
        }
        return crlf
    }
}
