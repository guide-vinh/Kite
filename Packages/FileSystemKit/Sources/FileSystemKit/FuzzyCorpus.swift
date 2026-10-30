/// Every indexed path's folded units and position bonuses in flat arrays, so a keystroke scans contiguous memory with
/// no per-candidate allocation or closure (this keeps Debug builds fast enough too).
///
/// Each candidate also has a 64-bit mask of the units it contains (letters and digits one bit each, other units
/// hashed into the remaining bits); a candidate whose mask lacks a bit of the query's mask cannot match and is skipped
/// before any scoring.
struct FuzzyCorpus {
    private static let letterCount: UInt16 = 26
    private static let digitCount: UInt16 = 10
    private static let maskBits: UInt16 = 64

    private var units: [UInt16] = []
    private var bonus: [Int32] = []
    /// `starts[i] ..< starts[i + 1]` are candidate `i`'s units.
    private var starts: [Int] = [0]
    private var masks: [UInt64] = []
    private var maxWidth = 0

    init(_ candidates: [FuzzyCandidate]) {
        let total = candidates.reduce(0) { $0 + $1.folded.count }
        units.reserveCapacity(total)
        bonus.reserveCapacity(total)
        starts.reserveCapacity(candidates.count + 1)
        masks.reserveCapacity(candidates.count)
        for candidate in candidates {
            units.append(contentsOf: candidate.folded)
            bonus.append(contentsOf: candidate.positionBonus)
            starts.append(units.count)
            masks.append(Self.mask(candidate.folded))
            maxWidth = max(maxWidth, candidate.folded.count)
        }
    }

    /// The number of folded units of candidate `index`.
    func length(of index: Int) -> Int {
        starts[index + 1] - starts[index]
    }

    /// The mask bit of one folded unit.
    static func bit(_ unit: UInt16) -> UInt64 {
        let letterA = UInt16(UInt8(ascii: "a"))
        let digitZero = UInt16(UInt8(ascii: "0"))
        let position: UInt16 = if unit >= letterA, unit < letterA + letterCount {
            unit - letterA
        } else if unit >= digitZero, unit < digitZero + digitCount {
            letterCount + unit - digitZero
        } else {
            letterCount + digitCount + unit % (maskBits - letterCount - digitCount)
        }
        return 1 << UInt64(position)
    }

    static func mask(_ units: [UInt16]) -> UInt64 {
        units.reduce(0) { $0 | bit($1) }
    }

    /// Calls `visit(index, score)` for every candidate that matches `query` (folded units), in index order.
    /// Returns `false` (and stops) when the current task is cancelled; checked every `cancellationStride` candidates.
    func scores(query: [UInt16], cancellationStride: Int, visit: (Int, Int32) -> Void) -> Bool {
        guard !query.isEmpty else { return true }
        let queryMask = Self.mask(query)
        var rows = [Int32](repeating: 0, count: 2 * maxWidth)
        var low = [Int](repeating: 0, count: query.count)
        var high = [Int](repeating: 0, count: query.count)
        return withScratch(&rows, &low, &high) { rows, low, high in
            units.withUnsafeBufferPointer { units in
                bonus.withUnsafeBufferPointer { bonus in
                    query.withUnsafeBufferPointer { query in
                        for index in masks.indices {
                            if index % cancellationStride == 0, Task.isCancelled {
                                return false
                            }
                            guard masks[index] & queryMask == queryMask else { continue }
                            let range = starts[index] ..< starts[index + 1]
                            guard range.count >= query.count else { continue }
                            let scorer = FuzzyBandScorer(
                                query: query,
                                units: UnsafeBufferPointer(rebasing: units[range]),
                                bonus: UnsafeBufferPointer(rebasing: bonus[range])
                            )
                            if let score = scorer.best(rows: rows, low: low, high: high) {
                                visit(index, score)
                            }
                        }
                        return true
                    }
                }
            }
        }
    }

    private func withScratch(
        _ rows: inout [Int32],
        _ low: inout [Int],
        _ high: inout [Int],
        _ body: (UnsafeMutableBufferPointer<Int32>, UnsafeMutableBufferPointer<Int>, UnsafeMutableBufferPointer<Int>)
            -> Bool
    ) -> Bool {
        rows.withUnsafeMutableBufferPointer { rows in
            low.withUnsafeMutableBufferPointer { low in
                high.withUnsafeMutableBufferPointer { high in
                    body(rows, low, high)
                }
            }
        }
    }
}
