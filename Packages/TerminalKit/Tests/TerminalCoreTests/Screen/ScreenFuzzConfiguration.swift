import Foundation

/// Sizes, input counts and seeds of the bounded screen fuzz tests (spec "Test strategy" D). Input sizes and the
/// `KITE_FUZZ_ITERATIONS` variable come from the parser's `FuzzConfiguration`.
enum ScreenFuzzConfiguration {
    /// Random-bytes inputs (4 KiB each) in `make test`, chosen to keep the test under 2 s in a parallel debug run.
    static let defaultRandomBytesIterations = 500
    /// Grammar inputs in `make test` (shorter than 4 KiB on average), same budget.
    static let defaultGrammarIterations = 1000
    /// Screen sizes (columns × rows); input `i` uses `sizes[i % sizes.count]`.
    static let sizes: [(columns: Int, rows: Int)] = [(80, 24), (1, 1), (2, 3), (13, 5), (132, 50)]
    /// Base seed of the random-bytes test; input `i` uses `FuzzConfiguration.seed(base:index:)`.
    static let randomBytesSeed: UInt64 = 0x5C4E_0000_0000_0011
    /// Base seed of the grammar-aware test.
    static let grammarSeed: UInt64 = 0x5C4E_0000_0000_0012
    /// Parallel cases per fuzz test.
    static let rangeCount = 8

    /// `KITE_FUZZ_ITERATIONS` when it is a number larger than `defaultCount`, else `defaultCount`.
    static func iterations(defaultCount: Int) -> Int {
        guard let text = ProcessInfo.processInfo.environment[FuzzConfiguration.iterationsVariable],
              let value = Int(text)
        else {
            return defaultCount
        }
        return max(value, defaultCount)
    }

    static var randomBytesRanges: [Range<Int>] {
        inputRanges(total: iterations(defaultCount: defaultRandomBytesIterations))
    }

    static var grammarRanges: [Range<Int>] {
        inputRanges(total: iterations(defaultCount: defaultGrammarIterations))
    }

    /// `total` input indices cut into `rangeCount` consecutive ranges that together cover `0 ..< total`.
    static func inputRanges(total: Int) -> [Range<Int>] {
        (0 ..< rangeCount).map { part in
            (total * part / rangeCount) ..< (total * (part + 1) / rangeCount)
        }
    }

    static func size(forIndex index: Int) -> (columns: Int, rows: Int) {
        sizes[index % sizes.count]
    }
}
