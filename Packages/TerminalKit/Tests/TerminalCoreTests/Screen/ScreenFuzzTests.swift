import Testing

/// Bounded screen fuzzing in `make test` (spec "Test strategy" D): random bytes, and grammar inputs from
/// `ScreenGrammarGenerator` (with resizes and the round B sequences), fed into `TerminalEmulator` starting at 80×24,
/// 1×1, 2×3, 13×5 and 132×50 (input `i` uses size `i % 5`). Each input is checked with
/// `ScreenFuzzInvariants`; a failure names the seed, index, size and split so it can be replayed. Each test runs
/// once per index range (`ScreenFuzzConfiguration.randomBytesRanges` / `grammarRanges`), in parallel. The long run
/// (`LongFuzzTests`) calls the same per-index checks.
struct ScreenFuzzTests {
    @Test(arguments: ScreenFuzzConfiguration.randomBytesRanges)
    func randomBytesKeepScreenInvariants(indices: Range<Int>) {
        for index in indices {
            let violation = Self.randomBytesViolation(index: index)
            #expect(violation == nil, "random bytes: \(violation ?? "")")
            if violation != nil {
                return
            }
        }
    }

    @Test(arguments: ScreenFuzzConfiguration.grammarRanges)
    func grammarInputsKeepScreenInvariants(indices: Range<Int>) {
        for index in indices {
            let violation = Self.grammarViolation(index: index)
            #expect(violation == nil, "grammar: \(violation ?? "")")
            if violation != nil {
                return
            }
        }
    }

    @Test func inputRangesCoverEveryIndexOnce() {
        let counts = [
            ScreenFuzzConfiguration.iterations(defaultCount: ScreenFuzzConfiguration.defaultRandomBytesIterations),
            ScreenFuzzConfiguration.iterations(defaultCount: ScreenFuzzConfiguration.defaultGrammarIterations),
        ]
        for (ranges, total) in zip(
            [ScreenFuzzConfiguration.randomBytesRanges, ScreenFuzzConfiguration.grammarRanges],
            counts
        ) {
            #expect(ranges.count == ScreenFuzzConfiguration.rangeCount)
            #expect(Array(ranges.joined()) == Array(0 ..< total))
            #expect(ranges.allSatisfy { !$0.isEmpty })
        }
    }

    /// Random-bytes input `index` (seed `seed(base: randomBytesSeed, index:)`): its first violation, or `nil`.
    static func randomBytesViolation(index: Int) -> String? {
        let seed = FuzzConfiguration.seed(base: ScreenFuzzConfiguration.randomBytesSeed, index: index)
        var random = SplitMix64(seed: seed)
        let input = ParserFuzzTests.randomBytes(count: FuzzConfiguration.randomInputSize, using: &random)
        let split = Int(random.next() % UInt64(input.count + 1))
        return violation([.bytes(input)], seed: seed, index: index, split: split)
    }

    /// Grammar input `index` (seed `seed(base: grammarSeed, index:)`): its first violation, or `nil`.
    static func grammarViolation(index: Int) -> String? {
        let seed = FuzzConfiguration.seed(base: ScreenFuzzConfiguration.grammarSeed, index: index)
        var generator = ScreenGrammarGenerator(seed: seed)
        let steps = generator.makeSteps()
        let split = generator.grammar.int(0 ... steps.reduce(0) { $0 + $1.byteCount })
        return violation(steps, seed: seed, index: index, split: split)
    }

    /// The first violation of `steps` on the size of input `index`, named by seed, index, size and split.
    private static func violation(_ steps: [ScreenFuzzStep], seed: UInt64, index: Int, split: Int) -> String? {
        let size = ScreenFuzzConfiguration.size(forIndex: index)
        let violation = ScreenFuzzInvariants.check(steps, columns: size.columns, rows: size.rows, splitOffset: split)
        return violation.map { "seed \(seed) index \(index) size \(size.columns)x\(size.rows) split \(split): \($0)" }
    }
}
