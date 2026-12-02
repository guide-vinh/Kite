import Foundation

/// The width of every 256-scalar block of the Basic Multilingual Plane where all its scalars share one width, so
/// `UnicodeWidth.width(of:)` answers most text (Latin, Vietnamese, CJK, Hangul …) with one lookup instead of two
/// binary searches over `UnicodeWidthTable` (RESTOREPERF: in debug builds each search step is several calls, paid
/// for every non-ASCII scalar). Derived from the same tables, so every answer is the one the tables give; a block
/// that mixes widths is `mixed`, and the caller searches the tables.
enum UnicodeWidthBlocks {
    /// A block whose scalars do not all share one width.
    static let mixed = UInt8.max
    /// Scalars below this are in the Basic Multilingual Plane, the part the blocks cover.
    static let planeEnd: UInt32 = 0x10000
    /// Scalars per block, as a shift: block `value >> blockShift`.
    static let blockShift: UInt32 = 8

    /// The width of each block (`UnicodeWidth.zero`, `.narrow` or `.wide`), or `mixed`.
    static let widths: ContiguousArray<UInt8> = summary()

    private static var blockSize: Int {
        1 << Int(blockShift)
    }

    private static var blockCount: Int {
        Int(planeEnd) >> Int(blockShift)
    }

    private static func summary() -> ContiguousArray<UInt8> {
        let zeroCover = coverage(of: UnicodeWidthTable.zeroWidth)
        let wideCover = coverage(of: UnicodeWidthTable.doubleWidth)
        var widths = ContiguousArray(repeating: mixed, count: blockCount)
        for block in 0 ..< blockCount {
            switch (zeroCover[block], wideCover[block]) {
            case (0, 0): widths[block] = UInt8(UnicodeWidth.narrow)
            case (blockSize, 0): widths[block] = UInt8(UnicodeWidth.zero)
            case (0, blockSize): widths[block] = UInt8(UnicodeWidth.wide)
            default: break
            }
        }
        return widths
    }

    /// How many scalars of each block lie in the ranges of `pairs` (sorted, non-overlapping first/last pairs).
    private static func coverage(of pairs: ContiguousArray<UInt32>) -> [Int] {
        var counts = [Int](repeating: 0, count: blockCount)
        for pair in stride(from: 0, to: pairs.count - 1, by: 2) {
            var value = Int(pairs[pair])
            let last = min(Int(pairs[pair + 1]), Int(planeEnd) - 1)
            while value <= last {
                let block = value >> Int(blockShift)
                let blockLast = min(last, (block + 1) * blockSize - 1)
                counts[block] += blockLast - value + 1
                value = blockLast + 1
            }
        }
        return counts
    }
}
