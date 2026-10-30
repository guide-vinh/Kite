/// Every indexed path's folded units and position bonuses in flat arrays, so a keystroke scans contiguous memory with
/// no per-candidate allocation (the scan itself is `FuzzyCorpusScan`).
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
    /// `subset` (ascending candidate indices) limits the scan to those candidates; `nil` scans all of them.
    /// Returns `false` (and stops) when the current task is cancelled; checked every `cancellationStride` candidates.
    func scores(
        query: [UInt16],
        among subset: [Int]?,
        cancellationStride: Int,
        visit: (Int, Int32) -> Void
    ) -> Bool {
        guard !query.isEmpty else { return true }
        let queryMask = Self.mask(query)
        let rows = UnsafeMutablePointer<Int32>.allocate(capacity: 2 * maxWidth)
        let low = UnsafeMutablePointer<Int>.allocate(capacity: query.count)
        let high = UnsafeMutablePointer<Int>.allocate(capacity: query.count)
        defer {
            rows.deallocate()
            low.deallocate()
            high.deallocate()
        }
        return units.withUnsafeBufferPointer { units in
            bonus.withUnsafeBufferPointer { bonus in
                starts.withUnsafeBufferPointer { starts in
                    masks.withUnsafeBufferPointer { masks in
                        query.withUnsafeBufferPointer { query in
                            // An empty buffer may have no base address; then no candidate can match.
                            guard let unitBase = units.baseAddress, let bonusBase = bonus.baseAddress,
                                  let startBase = starts.baseAddress, let maskBase = masks.baseAddress,
                                  let queryBase = query.baseAddress else { return true }
                            let scan = FuzzyCorpusScan(
                                units: unitBase, bonus: bonusBase, starts: startBase, masks: maskBase,
                                count: masks.count, maxWidth: maxWidth,
                                query: queryBase, queryCount: query.count, queryMask: queryMask,
                                rows: rows, low: low, high: high
                            )
                            return scan.run(subset: subset, cancellationStride: cancellationStride, visit: visit)
                        }
                    }
                }
            }
        }
    }
}
