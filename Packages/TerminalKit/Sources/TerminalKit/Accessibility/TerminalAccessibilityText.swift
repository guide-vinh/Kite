import Foundation
import TerminalCore

/// The text an assistive app reads from the own terminal view (brief T15, ADR 0031 D8, spec TE-A11Y-01/02). Pure:
/// built from the rows the view draws (the viewport's rows when scrolled up, else the screen's) and the cursor.
///
/// - `string`: the rows joined by `"\n"`, each without its trailing blanks; wide tails are skipped and a cluster
///   (base + combining marks, a ZWJ sequence) is kept whole. Indexes are UTF-16 offsets into it (`NSRange`).
/// - Line `n` is row `n`; its range runs from its first character up to and including its newline (the last line
///   has none), so every index belongs to exactly one line and the end of the text belongs to the last line.
/// - The insertion point is the cursor's index, clamped to its line's end when the cursor is right of the text;
///   nil when the cursor is hidden or not in the view.
struct TerminalAccessibilityText: Sendable, Equatable {
    static let newline: Unicode.Scalar = "\n"

    let string: String
    let lines: [TerminalAccessibilityLine]
    let insertionPoint: Int?
    /// UTF-16 length of `string`.
    let length: Int

    /// - Parameter cursor: the cursor in view rows and columns, or nil when it is hidden or below the view.
    init(rows: [TerminalRow], cursor: TerminalCursorPosition?) {
        var scalars = String.UnicodeScalarView()
        var lines: [TerminalAccessibilityLine] = []
        lines.reserveCapacity(rows.count)
        var start = 0
        for (index, row) in rows.enumerated() {
            if index > 0 {
                scalars.append(Self.newline)
                start += 1
            }
            let read = TerminalAccessibilityLine.reading(row, start: start)
            lines.append(read.line)
            scalars.append(contentsOf: read.scalars)
            start = read.line.end
        }
        string = String(scalars)
        self.lines = lines
        length = start
        insertionPoint = cursor.flatMap { position in
            lines.indices.contains(position.row) ? lines[position.row].index(ofColumn: position.column) : nil
        }
    }

    /// The text of `row` as a line of the accessibility text (trailing blanks dropped).
    static func lineText(of row: TerminalRow) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: TerminalAccessibilityLine.reading(row, start: 0).scalars)
        return String(scalars)
    }

    /// The line holding text index `index` (clamped to the text); 0 when there are no lines.
    func line(forCharacterIndex index: Int) -> Int {
        let index = min(max(index, 0), length)
        var low = 0
        var high = lines.count
        // The last line whose start is at or before `index`.
        while high - low > 1 {
            let middle = (low + high) / 2
            if lines[middle].start <= index {
                low = middle
            } else {
                high = middle
            }
        }
        return low
    }

    /// The range of line `line`, its newline included; nil when there is no such line.
    func range(forLine line: Int) -> Range<Int>? {
        guard lines.indices.contains(line) else {
            return nil
        }
        let upper = line + 1 < lines.count ? lines[line + 1].start : length
        return lines[line].start ..< upper
    }

    /// The row and column where text index `index` (clamped) sits: its character's head, or the line's end column
    /// for a newline or the end of the text. Nil when there are no lines.
    func position(forCharacterIndex index: Int) -> TerminalCursorPosition? {
        guard !lines.isEmpty else {
            return nil
        }
        let row = line(forCharacterIndex: index)
        return TerminalCursorPosition(row: row, column: lines[row].column(atIndex: min(max(index, 0), length)))
    }

    /// The text index of the character at (`row`, `column`) (row clamped to the lines; a wide tail gives its head;
    /// right of the text: the line's end).
    func characterIndex(row: Int, column: Int) -> Int {
        guard !lines.isEmpty else {
            return 0
        }
        return lines[min(max(row, 0), lines.count - 1)].index(ofColumn: column)
    }

    /// The range of the character at (`row`, `column`), or an empty range at the line's end right of the text.
    func characterRange(row: Int, column: Int) -> Range<Int> {
        let index = characterIndex(row: row, column: column)
        guard !lines.isEmpty, let segment = lines[line(forCharacterIndex: index)].segment(containing: index) else {
            return index ..< index
        }
        return index ..< index + segment.length
    }

    /// The text of `range`, or nil when it is not inside the text.
    func substring(_ range: Range<Int>) -> String? {
        guard range.lowerBound >= 0, range.upperBound <= length else {
            return nil
        }
        return (string as NSString).substring(with: NSRange(location: range.lowerBound, length: range.count))
    }
}
