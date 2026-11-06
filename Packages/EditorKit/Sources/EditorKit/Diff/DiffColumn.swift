/// The rows one diff view shows, with what the view needs without walking them: the text find works on, each row's
/// offset in it, and the rows that are hunk headers. Built off the main thread (`DiffRowBuilder`).
public struct DiffColumn: Sendable, Equatable {
    public let rows: [DiffRow]
    /// The indices of the hunk header rows, ascending.
    public let hunkRows: [Int]
    /// Every row's text, one per line: what find and copy see.
    public let text: String
    /// The UTF-16 offset of each row in `text`.
    public let rowOffsets: [Int]
    /// The widest row in columns, tabs expanded (`DiffLimits.estimatedTabColumns`): sets the scrollable width.
    public let widestRowColumns: Int

    public init(rows: [DiffRow]) {
        self.rows = rows
        var hunkRows: [Int] = []
        var offsets: [Int] = []
        offsets.reserveCapacity(rows.count)
        var offset = 0
        var widest = 0
        for (index, row) in rows.enumerated() {
            if row.kind == .hunk {
                hunkRows.append(index)
            }
            offsets.append(offset)
            let length = row.text.utf16.count
            offset += length + 1
            widest = max(widest, Self.columns(of: row.text, length: length))
        }
        self.hunkRows = hunkRows
        rowOffsets = offsets
        widestRowColumns = widest
        text = rows.map(\.text).joined(separator: "\n")
    }

    /// The UTF-16 length of `text`.
    public var length: Int {
        max(0, (rowOffsets.last ?? 0) + (rows.last?.text.utf16.count ?? 0))
    }

    /// The row holding the UTF-16 offset `location` (clamped to the rows).
    public func row(containing location: Int) -> Int {
        var lower = 0
        var upper = rowOffsets.count
        while upper - lower > 1 {
            let middle = (lower + upper) / 2
            if rowOffsets[middle] <= location {
                lower = middle
            } else {
                upper = middle
            }
        }
        return lower
    }

    private static func columns(of text: String, length: Int) -> Int {
        let tabs = text.utf8.reduce(0) { $0 + ($1 == DiffLimits.tabByte ? 1 : 0) }
        return length + tabs * (DiffLimits.estimatedTabColumns - 1)
    }
}
