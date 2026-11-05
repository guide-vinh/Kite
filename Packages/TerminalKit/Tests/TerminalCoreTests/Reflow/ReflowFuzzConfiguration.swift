/// Counts, sizes and seeds of the bounded reflow fuzz tests (brief T13). Chosen so the three tests together take a
/// few seconds in a debug build; `KITE_FUZZ_ITERATIONS` raises the input count like the other fuzz tests.
enum ReflowFuzzConfiguration {
    /// Inputs per test in `make test`.
    static let defaultIterations = 400
    /// Tokens of generated output per input.
    static let tokenCounts = 10 ... 60
    /// Resizes applied after the output, per input.
    static let resizeCounts = 1 ... 6
    /// Widths used (at least 2: a 1-column screen drops wide characters, so text would not be preserved).
    static let columns = 2 ... 100
    static let rows = 1 ... 12
    /// Letters in a long run token.
    static let longRunLengths = 20 ... 160
    /// Letters in a word token.
    static let wordLengths = 1 ... 12
    /// Spaces in a spaces token.
    static let spaceCounts = 1 ... 4
    /// Indexed colours used by SGR tokens.
    static let colours = 1 ... 7
    static let structureSeed: UInt64 = 0x2EF1_0000_0000_0001
    static let textSeed: UInt64 = 0x2EF1_0000_0000_0002
    static let roundTripSeed: UInt64 = 0x2EF1_0000_0000_0003

    /// `defaultIterations` (or `KITE_FUZZ_ITERATIONS`) inputs cut into the screen fuzz's parallel ranges.
    static var inputRanges: [Range<Int>] {
        ScreenFuzzConfiguration.inputRanges(total: ScreenFuzzConfiguration.iterations(defaultCount: defaultIterations))
    }
}
