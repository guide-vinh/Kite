import Foundation

/// Line and offset arithmetic on editor text, in UTF-16 offsets (the unit of Accessibility text ranges). Lines are
/// separated by "\n"; a text without a final newline has no empty last line.
public enum EditorTextLines {
    public static func lines(_ text: String) -> [String] {
        text.components(separatedBy: "\n")
    }

    /// The range of line `index`'s content (without its newline), or `nil` past the last line.
    public static func range(ofLine index: Int, in text: String) -> NSRange? {
        let all = lines(text)
        guard index >= 0, index < all.count else { return nil }
        let start = all[..<index].reduce(0) { $0 + $1.utf16.count + 1 }
        return NSRange(location: start, length: all[index].utf16.count)
    }

    /// The first line containing `needle`.
    public static func line(containing needle: String, in text: String) -> Int? {
        lines(text).firstIndex { $0.contains(needle) }
    }

    /// The first empty line (only whitespace counts as empty too).
    public static func firstBlankLine(in text: String) -> Int? {
        lines(text).firstIndex { $0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    /// The UTF-16 offset of the first `needle` at or after `start`.
    public static func offset(of needle: String, in text: String, from start: Int = 0) -> Int? {
        let units = Array(text.utf16)
        let target = Array(needle.utf16)
        guard !target.isEmpty, start >= 0, units.count >= target.count, start <= units.count - target.count else {
            return nil
        }
        for index in start ... units.count - target.count where Array(units[index ..< index + target.count]) == target {
            return index
        }
        return nil
    }

    /// How often `needle` occurs in `text` (not overlapping).
    public static func occurrences(of needle: String, in text: String) -> Int {
        guard !needle.isEmpty else { return 0 }
        return text.components(separatedBy: needle).count - 1
    }

    /// The UTF-16 offsets where lines `indexes` start.
    public static func lineStarts(_ indexes: [Int], in text: String) -> [Int] {
        indexes.compactMap { range(ofLine: $0, in: text)?.location }
    }

    /// Whether every line in `indexes` begins with `prefix`.
    public static func linesBegin(_ indexes: [Int], with prefix: String, in text: String) -> Bool {
        let all = lines(text)
        return indexes.allSatisfy { $0 >= 0 && $0 < all.count && all[$0].hasPrefix(prefix) }
    }
}
