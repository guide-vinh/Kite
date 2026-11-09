import Foundation

/// The text find searches in a split diff: both columns in reading order, row by row, the left cell before the right.
/// A context or hunk row shows its text in both columns, so it is here twice, as the highlights on screen are. Pure and
/// built off the main thread with the document; the columns are row-aligned (`DiffRowBuilder`), fillers being empty.
struct DiffSplitText: Sendable, Equatable {
    static let empty = DiffSplitText(old: DiffColumn(rows: []), new: DiffColumn(rows: []))

    let string: String
    /// Two entries a row, old cell then new: the UTF-16 offset of each cell in `string`.
    private let cellStarts: [Int]
    /// The same cells: the UTF-16 offset of each in its own column's text.
    private let columnStarts: [Int]
    private let length: Int

    init(old: DiffColumn, new: DiffColumn) {
        let rowCount = min(old.rows.count, new.rows.count)
        var cells: [String] = []
        var starts: [Int] = []
        var locals: [Int] = []
        cells.reserveCapacity(rowCount * 2)
        starts.reserveCapacity(rowCount * 2)
        locals.reserveCapacity(rowCount * 2)
        var offset = 0
        for row in 0 ..< rowCount {
            for column in [old, new] {
                cells.append(column.rows[row].text)
                starts.append(offset)
                locals.append(column.rowOffsets[row])
                offset += column.rows[row].text.utf16.count + 1
            }
        }
        string = cells.joined(separator: "\n")
        cellStarts = starts
        columnStarts = locals
        length = max(0, offset - 1)
    }

    /// Where `range` of `string` falls; `nil` for a range outside the text or running out of its cell (only a search
    /// with a line break can do that, and neighbours in this text are not neighbours on screen).
    func place(of range: NSRange) -> DiffSplitPlace? {
        guard range.location >= 0, range.length >= 0, NSMaxRange(range) <= length, !cellStarts.isEmpty else {
            return nil
        }
        let cell = lastIndex(in: cellStarts, atOrBefore: range.location)
        guard NSMaxRange(range) <= end(ofCell: cell) else {
            return nil
        }
        let local = columnStarts[cell] + range.location - cellStarts[cell]
        return DiffSplitPlace(
            side: cell.isMultiple(of: 2) ? .old : .new, row: cell / 2,
            range: NSRange(location: local, length: range.length)
        )
    }

    /// The range of `string` for `range` of the column on `side`, cut at the end of its row.
    func range(of range: NSRange, on side: DiffSplitPlace.Side) -> NSRange {
        guard !cellStarts.isEmpty else {
            return NSRange(location: 0, length: 0)
        }
        let cell = cell(on: side, atOrBefore: range.location)
        let location = min(cellStarts[cell] + max(0, range.location - columnStarts[cell]), end(ofCell: cell))
        return NSRange(location: location, length: min(range.length, end(ofCell: cell) - location))
    }

    /// The cell holding `location` of `string`, whole: what a find client reports as one view's range.
    func cellRange(containing location: Int) -> NSRange {
        guard !cellStarts.isEmpty else {
            return NSRange(location: 0, length: 0)
        }
        let cell = lastIndex(in: cellStarts, atOrBefore: location)
        return NSRange(location: cellStarts[cell], length: end(ofCell: cell) - cellStarts[cell])
    }

    /// The part of `string` from row `first`'s left cell through row `last`'s right cell.
    func range(fromRow first: Int, throughRow last: Int) -> NSRange {
        let start = first * 2
        let end = last * 2 + 1
        guard cellStarts.indices.contains(start), cellStarts.indices.contains(end) else {
            return NSRange(location: 0, length: 0)
        }
        return NSRange(location: cellStarts[start], length: self.end(ofCell: end) - cellStarts[start])
    }

    private func end(ofCell cell: Int) -> Int {
        cell + 1 < cellStarts.count ? cellStarts[cell + 1] - 1 : length
    }

    /// The last index whose value is at or before `location` (`starts` ascends and is not empty).
    private func lastIndex(in starts: [Int], atOrBefore location: Int) -> Int {
        var lower = 0
        var upper = starts.count
        while upper - lower > 1 {
            let middle = (lower + upper) / 2
            if starts[middle] <= location {
                lower = middle
            } else {
                upper = middle
            }
        }
        return lower
    }

    private func cell(on side: DiffSplitPlace.Side, atOrBefore location: Int) -> Int {
        var lower = 0
        var upper = columnStarts.count / 2
        while upper - lower > 1 {
            let middle = (lower + upper) / 2
            if columnStarts[middle * 2 + side.rawValue] <= location {
                lower = middle
            } else {
                upper = middle
            }
        }
        return lower * 2 + side.rawValue
    }
}
