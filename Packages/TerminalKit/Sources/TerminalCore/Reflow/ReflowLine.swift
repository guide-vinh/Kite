import Foundation

/// A logical line gathered for reflow (brief T13 item 3): the characters of consecutive rows joined while they are
/// soft-wrapped, wrap padding dropped. Offsets are in columns from the start of the line.
struct ReflowLine: Sendable {
    private(set) var cells: [ReflowCell] = []
    /// Columns covered by `cells`.
    private(set) var columns = 0
    /// Columns up to the end of the last cell that is not a default blank (the line's trimmed length).
    private(set) var contentColumns = 0
    /// Columns that trimming must keep because a cursor stands after them.
    private var keptColumns = 0
    /// The shell marks of every source row, merged (brief 49 Peer 1); the line's first wrapped row gets them.
    private(set) var shellMarks = TerminalShellRowMarks()

    /// Adds a source row's shell marks.
    mutating func merge(_ marks: TerminalShellRowMarks) {
        shellMarks = shellMarks.merged(with: marks)
    }

    /// The columns wrapped again: the content, and any blanks before a cursor's offset. The cursor's own blank is
    /// not placed: the cursor goes just after the kept cells, which is that blank's column when it fits on the row,
    /// else a pending wrap at the end of the full row (so a real cursor and a pending wrap swap back exactly).
    var keptLength: Int {
        max(contentColumns, min(keptColumns, columns))
    }

    mutating func append(_ cell: ReflowCell) {
        cells.append(cell)
        columns += cell.columns
        if !cell.isDefaultBlank {
            contentColumns = columns
        }
    }

    /// Appends default blanks until the line covers `end` columns.
    mutating func padBlanks(through end: Int) {
        while columns < end {
            append(.blank)
        }
    }

    /// Keeps the blanks before `end` (a cursor's offset) from being trimmed.
    mutating func keep(through end: Int) {
        keptColumns = max(keptColumns, end)
    }

    /// Gives the cells at the end of the line whose link key is `key` the key `newKey`.
    mutating func replaceTrailingLinkKey(_ key: Int, with newKey: Int) {
        var index = cells.count - 1
        while index >= 0, cells[index].linkKey == key {
            cells[index].linkKey = newKey
            index -= 1
        }
    }
}
