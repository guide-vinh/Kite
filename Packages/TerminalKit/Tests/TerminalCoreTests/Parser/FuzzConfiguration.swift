import Foundation

/// Sizes and seeds of the bounded parser fuzz tests (spec "Test strategy" D, TE-PAR-08).
enum FuzzConfiguration {
    /// Inputs per fuzz test in `make test`.
    static let defaultIterations = 2000
    /// Bytes per random input (4 KiB).
    static let randomInputSize = 4096
    /// Environment variable that sets a larger input count for long opt-in runs.
    static let iterationsVariable = "KITE_FUZZ_ITERATIONS"
    /// Base seed of the random-bytes test; input `i` uses `seed(base:index:)`.
    static let randomBytesSeed: UInt64 = 0x7E57_0000_0000_0001
    /// Base seed of the grammar-aware test.
    static let grammarSeed: UInt64 = 0x7E57_0000_0000_0002

    /// The input count: `KITE_FUZZ_ITERATIONS` when it is a number larger than the default, else the default.
    static var iterations: Int {
        guard let text = ProcessInfo.processInfo.environment[iterationsVariable], let value = Int(text) else {
            return defaultIterations
        }
        return max(value, defaultIterations)
    }

    /// Each fuzz test runs as this many parameterised cases over consecutive index ranges, so Swift Testing can run
    /// them in parallel. Input `index` keeps the same seed whatever range it falls in.
    static let rangeCount = 8

    /// `iterations` input indices cut into `rangeCount` consecutive ranges that together cover `0 ..< iterations`.
    static var inputRanges: [Range<Int>] {
        let total = iterations
        return (0 ..< rangeCount).map { part in
            (total * part / rangeCount) ..< (total * (part + 1) / rangeCount)
        }
    }

    /// The seed of input `index`, so a failure can be replayed on its own.
    static func seed(base: UInt64, index: Int) -> UInt64 {
        base &+ UInt64(index)
    }
}
