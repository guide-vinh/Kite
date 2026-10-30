/// The dynamic-programming table of `FuzzyMatcher`: `cell[i][j]` is the best score of an alignment of the first
/// `i + 1` query units whose last unit is matched at path unit `j` (`FuzzyScoring.impossible` when there is none).
struct FuzzyScoreTable {
    private let width: Int
    private let height: Int
    private let positionBonus: [Int32]
    private var cells: [Int32]

    /// Fills the whole table (needed to recover the matched offsets).
    init(query: [UInt16], candidate: FuzzyCandidate) {
        width = candidate.folded.count
        height = query.count
        positionBonus = candidate.positionBonus
        var cells = [Int32](repeating: FuzzyScoring.impossible, count: width * height)
        let width = width
        cells.withUnsafeMutableBufferPointer { buffer in
            for row in 0 ..< query.count {
                let previous = row == 0 ? nil :
                    UnsafeMutableBufferPointer(rebasing: buffer[(row - 1) * width ..< row * width])
                let current = UnsafeMutableBufferPointer(rebasing: buffer[row * width ..< (row + 1) * width])
                Self.fill(row: row, query: query, candidate: candidate, previous: previous, current: current)
            }
        }
        self.cells = cells
    }

    /// The best score of the last row.
    var best: Int32 {
        cells[(height - 1) * width ..< height * width].max() ?? FuzzyScoring.impossible
    }

    /// The best score and the UTF-16 offsets of its alignment (ascending).
    func bestAlignment() -> (Int32, [Int]) {
        let lastRow = (height - 1) * width
        var column = 0
        for index in 0 ..< width where cells[lastRow + index] > cells[lastRow + column] {
            column = index
        }
        let score = cells[lastRow + column]
        var offsets = [column]
        for row in stride(from: height - 1, to: 0, by: -1) {
            column = predecessor(row: row, column: column)
            offsets.append(column)
        }
        return (score, offsets.reversed())
    }

    /// The column of the previous query unit in the best alignment ending at (`row`, `column`).
    private func predecessor(row: Int, column: Int) -> Int {
        let base = cells[row * width + column] - FuzzyScoring.match - positionBonus[column]
        let previousRow = (row - 1) * width
        if column >= 1 {
            let diagonal = cells[previousRow + column - 1]
            if diagonal > FuzzyScoring.impossible, diagonal + FuzzyScoring.consecutive == base {
                return column - 1
            }
        }
        var candidate = column - 2
        while candidate >= 0 {
            let value = cells[previousRow + candidate]
            let gap = FuzzyScoring.gapOpen + FuzzyScoring.gapExtend * Int32(column - 2 - candidate)
            if value > FuzzyScoring.impossible, value - gap == base {
                return candidate
            }
            candidate -= 1
        }
        return max(column - 1, 0) // Unreachable for a filled table: every valid cell has a predecessor.
    }

    /// One row of the recurrence:
    /// `cell[i][j] = match + bonus[j] + max(cell[i-1][j-1] + consecutive, max_{k<=j-2}(cell[i-1][k] - gap(j-1-k)))`.
    private static func fill(
        row: Int,
        query: [UInt16],
        candidate: FuzzyCandidate,
        previous: UnsafeMutableBufferPointer<Int32>?,
        current: UnsafeMutableBufferPointer<Int32>
    ) {
        let needle = query[row]
        candidate.folded.withUnsafeBufferPointer { units in
            candidate.positionBonus.withUnsafeBufferPointer { bonus in
                guard let previous else {
                    for column in 0 ..< units.count {
                        current[column] = units[column] == needle
                            ? FuzzyScoring.match + bonus[column] : FuzzyScoring.impossible
                    }
                    return
                }
                fillFollowing(needle: needle, units: units, bonus: bonus, previous: previous, current: current)
            }
        }
    }

    private static func fillFollowing(
        needle: UInt16,
        units: UnsafeBufferPointer<UInt16>,
        bonus: UnsafeBufferPointer<Int32>,
        previous: UnsafeMutableBufferPointer<Int32>,
        current: UnsafeMutableBufferPointer<Int32>
    ) {
        let impossible = FuzzyScoring.impossible
        var gapBest = impossible
        current[0] = impossible
        for column in 1 ..< units.count {
            if column >= 2 {
                gapBest = max(gapBest - FuzzyScoring.gapExtend, previous[column - 2] - FuzzyScoring.gapOpen)
            }
            guard units[column] == needle else {
                current[column] = impossible
                continue
            }
            let diagonal = previous[column - 1]
            var best = gapBest > impossible ? gapBest : impossible
            if diagonal > impossible {
                best = max(best, diagonal + FuzzyScoring.consecutive)
            }
            current[column] = best > impossible ? best + FuzzyScoring.match + bonus[column] : impossible
        }
    }
}
