import Foundation

/// The plain text a restored tab shows again (brief 49 Peer 5, FR-TERM-25). Pure; used by both engines.
///
/// - `tail` walks a buffer's physical lines back from the newest and stops once it holds enough for the limits, so a
///   long scrollback is never read whole (each engine calls it where reading the buffer is safe: Kite's own terminal
///   on a copy of the screen, SwiftTerm on the main actor).
/// - `text` joins soft-wrapped lines into logical lines, drops the blank lines at the end and keeps the **last**
///   logical lines within both limits (`maxLines` lines, `maxBytes` UTF-8 bytes including the `\n` between them).
///   When the newest line alone is longer than `maxBytes`, its end is kept, cut at a character boundary.
public enum TerminalPlainTextExport {
    private static let newline = "\n"

    /// The newest physical lines of a buffer of `count` lines, oldest first, read through `line` (index 0 = oldest):
    /// enough to make `maxLines` non-blank logical lines, or a little more than `maxBytes` of text.
    public static func tail(
        count: Int,
        maxLines: Int,
        maxBytes: Int,
        line: (Int) -> TerminalPlainTextLine
    ) -> [TerminalPlainTextLine] {
        guard count > 0, maxLines > 0, maxBytes > 0 else {
            return []
        }
        var collected: [TerminalPlainTextLine] = []
        var completeLines = 0
        var bytes = 0
        var seenText = false
        for index in stride(from: count - 1, through: 0, by: -1) {
            // Past the byte limit: `text` keeps only the newest part of what is collected, so stop even mid-line.
            guard bytes <= maxBytes else {
                break
            }
            let next = line(index)
            // `next` ends a logical line: the one collected before it is complete.
            if !next.isSoftWrapped, seenText {
                completeLines += 1
                if completeLines >= maxLines {
                    break
                }
            }
            seenText = seenText || !next.text.isEmpty
            if seenText {
                bytes += next.text.utf8.count + (next.isSoftWrapped ? 0 : newline.utf8.count)
            }
            collected.append(next)
        }
        return collected.reversed()
    }

    /// `lines` (oldest first) as one text: logical lines joined by `\n`, within `maxLines` and `maxBytes`.
    public static func text(of lines: [TerminalPlainTextLine], maxLines: Int, maxBytes: Int) -> String {
        guard maxLines > 0, maxBytes > 0 else {
            return ""
        }
        var logical = logicalLines(of: lines)
        while logical.last?.isEmpty == true {
            logical.removeLast()
        }
        var kept = Array(logical.suffix(maxLines))
        var total = kept.reduce(0) { $0 + $1.utf8.count } + max(kept.count - 1, 0) * newline.utf8.count
        while total > maxBytes, kept.count > 1 {
            total -= kept.removeFirst().utf8.count + newline.utf8.count
        }
        if let only = kept.first, kept.count == 1, total > maxBytes {
            kept[0] = suffix(of: only, maxBytes: maxBytes)
        }
        return kept.joined(separator: newline)
    }

    /// Soft-wrapped lines joined to the line they continue on; each logical line without its trailing blanks.
    private static func logicalLines(of lines: [TerminalPlainTextLine]) -> [String] {
        var result: [String] = []
        var current = ""
        var isOpen = false
        for line in lines {
            current += line.text
            isOpen = true
            if !line.isSoftWrapped {
                result.append(current)
                current = ""
                isOpen = false
            }
        }
        if isOpen {
            result.append(TerminalPlainTextLine.trimmingTrailingBlanks(current))
        }
        return result
    }

    /// The end of `text` that fits in `maxBytes` UTF-8 bytes, starting at a character boundary.
    private static func suffix(of text: String, maxBytes: Int) -> String {
        var characters = Substring(text)
        while characters.utf8.count > maxBytes {
            characters = characters.dropFirst()
        }
        return String(characters)
    }
}
