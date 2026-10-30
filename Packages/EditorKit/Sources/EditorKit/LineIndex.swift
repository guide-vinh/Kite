import Foundation

/// The start offsets of a text's lines, in UTF-16 units (NSString compatible), updated incrementally on edits.
///
/// Lines are separated by `\n` only (a `\r` from a mixed-ending file stays inside its line). A text ending with
/// `\n` has an empty last line, so `"a\n"` has 2 lines and the empty text has 1.
struct LineIndex: Sendable, Equatable {
    private static let lineFeed = "\n"

    /// `lineStarts[i]` is the offset of line `i`'s first character; always starts with 0.
    private(set) var lineStarts: [Int]
    /// Length of the indexed text in UTF-16 units.
    private(set) var textLength: Int

    init(text: NSString) {
        lineStarts = [0] + Self.lineStarts(in: text, range: NSRange(location: 0, length: text.length))
        textLength = text.length
    }

    var lineCount: Int {
        lineStarts.count
    }

    /// The line holding `offset` (clamped to the text; an offset right after `\n` is on the next line).
    func line(containing offset: Int) -> Int {
        let target = min(max(0, offset), textLength)
        var low = 0
        var high = lineStarts.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if lineStarts[middle] <= target {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }

    /// Offset of `line`'s first character (clamped to the valid lines).
    func lineStart(_ line: Int) -> Int {
        lineStarts[min(max(0, line), lineStarts.count - 1)]
    }

    /// `line`'s characters without its line break.
    func contentRange(ofLine line: Int) -> NSRange {
        let clamped = min(max(0, line), lineStarts.count - 1)
        let start = lineStarts[clamped]
        let end = clamped + 1 < lineStarts.count ? lineStarts[clamped + 1] - 1 : textLength
        return NSRange(location: start, length: end - start)
    }

    /// Updates the index for an edit that is already applied to `text`.
    ///
    /// `editedRange` is the changed range in the NEW text and `changeInLength` the length difference, exactly as
    /// `NSTextStorage` reports them. Returns the old lines touched and how many lines replace them.
    @discardableResult
    mutating func applyEdit(editedRange: NSRange, changeInLength: Int, in text: NSString) -> LineIndexEdit {
        let lower = editedRange.location
        let oldUpper = lower + editedRange.length - changeInLength
        let firstLine = line(containing: lower)
        var removeEnd = firstLine + 1
        while removeEnd < lineStarts.count, lineStarts[removeEnd] <= oldUpper {
            removeEnd += 1
        }
        for index in removeEnd ..< lineStarts.count {
            lineStarts[index] += changeInLength
        }
        let inserted = Self.lineStarts(in: text, range: editedRange)
        lineStarts.replaceSubrange(firstLine + 1 ..< removeEnd, with: inserted)
        textLength += changeInLength
        return LineIndexEdit(oldLines: firstLine ..< removeEnd, newLineCount: inserted.count + 1)
    }

    /// The offsets right after each `\n` in `range` of `text`.
    private static func lineStarts(in text: NSString, range: NSRange) -> [Int] {
        var starts: [Int] = []
        var searchRange = range
        while searchRange.length > 0 {
            let found = text.range(of: lineFeed, options: .literal, range: searchRange)
            guard found.location != NSNotFound else {
                break
            }
            let next = NSMaxRange(found)
            starts.append(next)
            searchRange = NSRange(location: next, length: NSMaxRange(range) - next)
        }
        return starts
    }
}
