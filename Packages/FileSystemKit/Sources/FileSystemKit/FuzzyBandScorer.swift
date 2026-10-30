/// The score-only pass of `FuzzyMatcher`, restricted to the band of columns each query unit can occupy.
///
/// Query unit `i` can only be matched between its earliest position (greedy left-to-right match) and its latest
/// position (greedy right-to-left match); every other cell of `FuzzyScoreTable` is impossible. Computing only that
/// band gives the same best score with far fewer cells, which matters for 50k paths per keystroke.
///
/// Written for the unoptimized (Debug) build the app is run with: raw pointers (their subscripts are inlined even
/// without optimization) and `while` loops with plain comparisons, no ranges, `max` or other generic calls, which an
/// unoptimized build does not specialize.
struct FuzzyBandScorer {
    let query: UnsafePointer<UInt16>
    let queryCount: Int
    let units: UnsafePointer<UInt16>
    let bonus: UnsafePointer<Int32>
    let width: Int

    /// The best score, or `nil` when the query is empty, longer than the path or not a subsequence of it. `rows`
    /// holds at least `2 * width` cells, `low` and `high` at least `queryCount`; all are scratch, reused between
    /// candidates.
    func best(
        rows: UnsafeMutablePointer<Int32>,
        low: UnsafeMutablePointer<Int>,
        high: UnsafeMutablePointer<Int>
    ) -> Int32? {
        guard queryCount > 0, width >= queryCount, bounds(low: low, high: high) else { return nil }
        if queryCount == 1 {
            return singleUnitBest(low: low[0], high: high[0])
        }
        return bandBest(rows: rows, low: low, high: high)
    }

    /// Earliest (`low`) and latest (`high`) column of each query unit; `false` when the query does not fit.
    private func bounds(low: UnsafeMutablePointer<Int>, high: UnsafeMutablePointer<Int>) -> Bool {
        var position = 0
        var row = 0
        while row < queryCount {
            let needle = query[row]
            while position < width, units[position] != needle {
                position += 1
            }
            guard position < width else { return false }
            low[row] = position
            position += 1
            row += 1
        }
        position = width - 1
        row = queryCount - 1
        while row >= 0 {
            let needle = query[row]
            while units[position] != needle {
                position -= 1
            }
            high[row] = position
            position -= 1
            row -= 1
        }
        return true
    }

    private func singleUnitBest(low: Int, high: Int) -> Int32 {
        var best = FuzzyScoring.impossible
        let needle = query[0]
        var column = low
        while column <= high {
            if units[column] == needle {
                let score = FuzzyScoring.match + bonus[column]
                if score > best {
                    best = score
                }
            }
            column += 1
        }
        return best
    }

    private func bandBest(
        rows: UnsafeMutablePointer<Int32>,
        low: UnsafeMutablePointer<Int>,
        high: UnsafeMutablePointer<Int>
    ) -> Int32 {
        var previous = rows
        var current = rows + width
        let first = query[0]
        var column = low[0]
        while column <= high[0] {
            previous[column] = units[column] == first
                ? FuzzyScoring.match + bonus[column] : FuzzyScoring.impossible
            column += 1
        }
        var row = 1
        while row < queryCount {
            fillRow(row, previous: previous, current: current, low: low, high: high)
            let filled = current
            current = previous
            previous = filled
            row += 1
        }
        var best = FuzzyScoring.impossible
        let last = queryCount - 1
        column = low[last]
        while column <= high[last] {
            if previous[column] > best {
                best = previous[column]
            }
            column += 1
        }
        return best
    }

    /// Same recurrence as `FuzzyScoreTable`; cells of the previous row outside its band count as impossible.
    private func fillRow(
        _ row: Int,
        previous: UnsafeMutablePointer<Int32>,
        current: UnsafeMutablePointer<Int32>,
        low: UnsafeMutablePointer<Int>,
        high: UnsafeMutablePointer<Int>
    ) {
        let impossible = FuzzyScoring.impossible
        let previousLow = low[row - 1]
        let previousHigh = high[row - 1]
        let rowLow = low[row]
        let rowHigh = high[row]
        let needle = query[row]
        var gapBest = impossible
        var column = previousLow + 1
        while column <= rowHigh {
            gapBest -= FuzzyScoring.gapExtend
            let gapSource = column - 2
            if gapSource >= previousLow, gapSource <= previousHigh {
                let opened = previous[gapSource] - FuzzyScoring.gapOpen
                if opened > gapBest {
                    gapBest = opened
                }
            }
            if column >= rowLow {
                current[column] = cell(
                    column, needle: needle, gapBest: gapBest, previous: previous, previousHigh: previousHigh
                )
            }
            column += 1
        }
    }

    /// One cell: `needle` matched at `column`, after a gap (`gapBest`) or directly after the previous unit.
    private func cell(
        _ column: Int,
        needle: UInt16,
        gapBest: Int32,
        previous: UnsafeMutablePointer<Int32>,
        previousHigh: Int
    ) -> Int32 {
        let impossible = FuzzyScoring.impossible
        guard units[column] == needle else { return impossible }
        var best = gapBest > impossible ? gapBest : impossible
        if column - 1 <= previousHigh, previous[column - 1] > impossible {
            let contiguous = previous[column - 1] + FuzzyScoring.consecutive
            if contiguous > best {
                best = contiguous
            }
        }
        return best > impossible ? best + FuzzyScoring.match + bonus[column] : impossible
    }
}
