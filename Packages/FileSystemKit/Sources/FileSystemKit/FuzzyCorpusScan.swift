/// One keystroke's pass over a `FuzzyCorpus`: the corpus' flat buffers, the query and the scorer's scratch, as raw
/// pointers valid for the duration of `FuzzyCorpus.scores`.
///
/// Like `FuzzyBandScorer`, written so that the unoptimized (Debug) build stays fast: pointer subscripts and `while`
/// loops only, no `Array` subscripts, ranges or generic calls in the per-candidate path.
struct FuzzyCorpusScan {
    let units: UnsafePointer<UInt16>
    let bonus: UnsafePointer<Int32>
    /// `starts[i] ..< starts[i + 1]` are candidate `i`'s units.
    let starts: UnsafePointer<Int>
    let masks: UnsafePointer<UInt64>
    /// The number of candidates; `starts` has `count + 1` elements, `masks` `count`.
    let count: Int
    /// The widest candidate; `rows` holds `2 * maxWidth` cells.
    let maxWidth: Int
    let query: UnsafePointer<UInt16>
    let queryCount: Int
    let queryMask: UInt64
    let rows: UnsafeMutablePointer<Int32>
    let low: UnsafeMutablePointer<Int>
    let high: UnsafeMutablePointer<Int>

    /// Scores the candidates `0 ..< count`, or only `subset` (ascending) when given; see `FuzzyCorpus.scores`.
    func run(subset: [Int]?, cancellationStride: Int, visit: (Int, Int32) -> Void) -> Bool {
        guard let subset else {
            return run(total: count, indices: nil, cancellationStride: cancellationStride, visit: visit)
        }
        return subset.withUnsafeBufferPointer { indices in
            run(
                total: indices.count,
                indices: indices.baseAddress,
                cancellationStride: cancellationStride,
                visit: visit
            )
        }
    }

    private func run(
        total: Int,
        indices: UnsafePointer<Int>?,
        cancellationStride: Int,
        visit: (Int, Int32) -> Void
    ) -> Bool {
        var position = 0
        while position < total {
            if position % cancellationStride == 0, Task.isCancelled {
                return false
            }
            let index = if let indices {
                indices[position]
            } else {
                position
            }
            if let score = score(index) {
                visit(index, score)
            }
            position += 1
        }
        return true
    }

    /// Candidate `index`'s best score, or `nil` when it cannot match. An index outside `0 ..< count` (a stale subset)
    /// or a width beyond the scratch capacity is skipped rather than read out of bounds.
    private func score(_ index: Int) -> Int32? {
        guard index >= 0, index < count, masks[index] & queryMask == queryMask else { return nil }
        let start = starts[index]
        let width = starts[index + 1] - start
        guard width >= queryCount, width <= maxWidth else { return nil }
        let scorer = FuzzyBandScorer(
            query: query, queryCount: queryCount, units: units + start, bonus: bonus + start, width: width
        )
        return scorer.best(rows: rows, low: low, high: high)
    }
}
