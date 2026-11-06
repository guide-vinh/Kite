import CoreGraphics

/// Where rows sit vertically: all rows are `rowHeight` tall and hunk headers `hunkHeight`, so a row's top is arithmetic
/// on the sorted hunk rows (no table, whatever the row count).
struct DiffRowGeometry: Equatable {
    let rowCount: Int
    /// Ascending.
    let hunkRows: [Int]
    let rowHeight: CGFloat
    let hunkHeight: CGFloat

    var totalHeight: CGFloat {
        top(ofRow: rowCount)
    }

    /// The top of `row` (`rowCount` gives the bottom of the last row).
    func top(ofRow row: Int) -> CGFloat {
        let hunks = hunksBefore(row)
        return CGFloat(row - hunks) * rowHeight + CGFloat(hunks) * hunkHeight
    }

    func height(ofRow row: Int) -> CGFloat {
        isHunk(row) ? hunkHeight : rowHeight
    }

    /// The row under `y`, clamped to the rows; 0 without rows.
    func row(at y: CGFloat) -> Int {
        guard rowCount > 0 else {
            return 0
        }
        var lower = 0
        var upper = rowCount
        while upper - lower > 1 {
            let middle = (lower + upper) / 2
            if top(ofRow: middle) <= y {
                lower = middle
            } else {
                upper = middle
            }
        }
        return lower
    }

    /// The rows that intersect `minY ..< maxY`.
    func rows(from minY: CGFloat, to maxY: CGFloat) -> Range<Int> {
        guard rowCount > 0, maxY > minY else {
            return 0 ..< 0
        }
        return row(at: minY) ..< min(rowCount, row(at: maxY) + 1)
    }

    private func isHunk(_ row: Int) -> Bool {
        let index = hunksBefore(row)
        return index < hunkRows.count && hunkRows[index] == row
    }

    /// How many hunk rows are above `row` (binary search).
    private func hunksBefore(_ row: Int) -> Int {
        var lower = 0
        var upper = hunkRows.count
        while lower < upper {
            let middle = (lower + upper) / 2
            if hunkRows[middle] < row {
                lower = middle + 1
            } else {
                upper = middle
            }
        }
        return lower
    }
}
