import Foundation

/// Converts a 1-based line / column position to a UTF-16 range of a text (the storage's unit).
///
/// Columns and lengths count characters as the user sees them (grapheme clusters, Swift `Character`), so "é" or an
/// emoji is one column. Every input is clamped: a line before the first is the first, after the last is the last; a
/// column past the end of the line is the line end; the length stops at the line end (never crosses the line break).
enum TextPosition {
    static func range(line: Int, column: Int, length: Int, in text: NSString, index: LineIndex) -> NSRange {
        let lineNumber = min(max(line, 1), index.lineCount) - 1
        let content = index.contentRange(ofLine: lineNumber)
        let characters = text.substring(with: content)
        let first = max(column, 1) - 1
        let start = utf16Offset(ofCharacter: first, in: characters)
        let end = utf16Offset(ofCharacter: first + max(length, 0), in: characters)
        return NSRange(location: content.location + start, length: end - start)
    }

    /// The UTF-16 offset of the `count`th character of `text` (its end when `count` is past it).
    private static func utf16Offset(ofCharacter count: Int, in text: String) -> Int {
        let index = text.index(text.startIndex, offsetBy: count, limitedBy: text.endIndex) ?? text.endIndex
        return text.utf16.distance(from: text.utf16.startIndex, to: index)
    }
}
