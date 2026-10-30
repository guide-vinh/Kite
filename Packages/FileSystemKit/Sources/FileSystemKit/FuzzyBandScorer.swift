/// The score-only pass of `FuzzyMatcher`, restricted to the band of columns each query unit can occupy.
///
/// Query unit `i` can only be matched between its earliest position (greedy left-to-right match) and its latest
/// position (greedy right-to-left match); every other cell of `FuzzyScoreTable` is impossible. Computing only that
/// band gives the same best score with far fewer cells, which matters for 50k paths per keystroke.
struct FuzzyBandScorer {
    let query: UnsafeBufferPointer<UInt16>
    let units: UnsafeBufferPointer<UInt16>
    let bonus: UnsafeBufferPointer<Int32>

    /// The best score, or `nil` when the query is not a subsequence of the path. `rows` holds at least
    /// `2 * units.count` cells, `low` and `high` at least `query.count`; all are scratch, reused between candidates.
    func best(
        rows: UnsafeMutableBufferPointer<Int32>,
        low: UnsafeMutableBufferPointer<Int>,
        high: UnsafeMutableBufferPointer<Int>
    ) -> Int32? {
        guard bounds(low: low, high: high) else { return nil }
        if query.count == 1 {
            return singleUnitBest(low: low[0], high: high[0])
        }
        return bandBest(rows: rows, low: low, high: high)
    }

    /// Earliest (`low`) and latest (`high`) column of each query unit; `false` when the query does not fit.
    private func bounds(low: UnsafeMutableBufferPointer<Int>, high: UnsafeMutableBufferPointer<Int>) -> Bool {
        var position = 0
        for row in 0 ..< query.count {
            while position < units.count, units[position] != query[row] {
                position += 1
            }
            guard position < units.count else { return false }
            low[row] = position
            position += 1
        }
        position = units.count - 1
        for row in stride(from: query.count - 1, through: 0, by: -1) {
            while units[position] != query[row] {
                position -= 1
            }
            high[row] = position
            position -= 1
        }
        return true
    }

    private func singleUnitBest(low: Int, high: Int) -> Int32 {
        var best = FuzzyScoring.impossible
        for column in low ... high where units[column] == query[0] {
            best = max(best, FuzzyScoring.match + bonus[column])
        }
        return best
    }

    private func bandBest(
        rows: UnsafeMutableBufferPointer<Int32>,
        low: UnsafeMutableBufferPointer<Int>,
        high: UnsafeMutableBufferPointer<Int>
    ) -> Int32 {
        let width = units.count
        var previous = UnsafeMutableBufferPointer(rebasing: rows[0 ..< width])
        var current = UnsafeMutableBufferPointer(rebasing: rows[width ..< 2 * width])
        for column in low[0] ... high[0] {
            previous[column] = units[column] == query[0]
                ? FuzzyScoring.match + bonus[column] : FuzzyScoring.impossible
        }
        for row in 1 ..< query.count {
            fillRow(row, previous: previous, current: current, low: low, high: high)
            swap(&previous, &current)
        }
        var best = FuzzyScoring.impossible
        let last = query.count - 1
        for column in low[last] ... high[last] {
            best = max(best, previous[column])
        }
        return best
    }

    /// Same recurrence as `FuzzyScoreTable`; cells of the previous row outside its band count as impossible.
    private func fillRow(
        _ row: Int,
        previous: UnsafeMutableBufferPointer<Int32>,
        current: UnsafeMutableBufferPointer<Int32>,
        low: UnsafeMutableBufferPointer<Int>,
        high: UnsafeMutableBufferPointer<Int>
    ) {
        let impossible = FuzzyScoring.impossible
        let previousLow = low[row - 1]
        let previousHigh = high[row - 1]
        let needle = query[row]
        var gapBest = impossible
        for column in previousLow + 1 ... high[row] {
            let gapSource = column - 2
            if gapSource >= previousLow, gapSource <= previousHigh {
                gapBest = max(gapBest - FuzzyScoring.gapExtend, previous[gapSource] - FuzzyScoring.gapOpen)
            } else {
                gapBest -= FuzzyScoring.gapExtend
            }
            guard column >= low[row] else { continue }
            guard units[column] == needle else {
                current[column] = impossible
                continue
            }
            var best = gapBest > impossible ? gapBest : impossible
            if column - 1 <= previousHigh, previous[column - 1] > impossible {
                best = max(best, previous[column - 1] + FuzzyScoring.consecutive)
            }
            current[column] = best > impossible ? best + FuzzyScoring.match + bonus[column] : impossible
        }
    }
}
