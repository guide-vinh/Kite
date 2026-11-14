import Foundation

/// Wraps a logical line at a width (brief T13 item 4) and maps cursor offsets onto the new rows (item 7).
enum ReflowWrapper {
    /// The rows of `line` wrapped at `columns` (≥ 1), and the position of each offset of `targets` (columns from the
    /// line's start). Only the line's kept length is wrapped: trailing default blanks after the content and after
    /// every cursor are dropped. A character that would cross the edge starts the next row; when a wide character's
    /// head would land in the last column, that column is left as wrap padding. Every row but the last is
    /// soft-wrapped; an empty line gives one empty row. A wide character on a 1-column screen is dropped (as print
    /// drops it).
    static func wrap(
        _ line: ReflowLine,
        columns: Int,
        targets: [Int]
    ) -> (rows: [ReflowRow], positions: [ReflowPosition]) {
        var rows: [ReflowRow] = []
        var positions = [ReflowPosition?](repeating: nil, count: targets.count)
        var row = ReflowRow()
        row.shellMarks = line.shellMarks
        var column = 0
        var offset = 0
        let kept = line.keptLength
        for cell in line.cells {
            guard offset < kept else {
                break
            }
            let width = cell.columns
            let fits = width <= columns
            if fits, column + width > columns {
                row.isSoftWrapped = true
                row.hasWrapPadding = column < columns
                rows.append(row)
                row = ReflowRow()
                column = 0
            }
            place(
                targets,
                in: offset ..< offset + width,
                at: ReflowPosition(row: rows.count, column: column),
                &positions
            )
            if fits {
                row.cells.append(cell)
                row.hasContent = row.hasContent || offset < line.contentColumns
                column += width
            }
            offset += width
        }
        place(targets, in: offset ..< Int.max, at: ReflowPosition(row: rows.count, column: column), &positions)
        rows.append(row)
        return (rows, positions.map { $0 ?? ReflowPosition(row: rows.count - 1, column: column) })
    }

    /// Sets the position of each target not placed yet whose offset is in `offsets`: `start`, moved right by the
    /// target's distance from the range's start (a cursor on a wide tail stays on the tail).
    private static func place(
        _ targets: [Int],
        in offsets: Range<Int>,
        at start: ReflowPosition,
        _ positions: inout [ReflowPosition?]
    ) {
        for (index, target) in targets.enumerated() where positions[index] == nil && offsets.contains(target) {
            let distance = offsets.upperBound == Int.max ? 0 : target - offsets.lowerBound
            positions[index] = ReflowPosition(row: start.row, column: start.column + distance)
        }
    }
}
