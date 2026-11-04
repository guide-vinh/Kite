import Testing

/// Bounded screen fuzzing in `make test` (spec "Test strategy" D): random bytes, and grammar inputs from
/// `ScreenGrammarGenerator` (with resizes and the round B sequences), fed into `TerminalEmulator` starting at 80×24,
/// 1×1, 2×3, 13×5 and 132×50 (input `i` uses size `i % 5`). Each input is checked with
/// `ScreenFuzzInvariants`; a failure names the seed, index, size and split so it can be replayed. Each test runs
/// once per index range (`ScreenFuzzConfiguration.randomBytesRanges` / `grammarRanges`), in parallel.
struct ScreenFuzzTests {
    @Test(arguments: ScreenFuzzConfiguration.randomBytesRanges)
    func randomBytesKeepScreenInvariants(indices: Range<Int>) {
        for index in indices {
            let seed = FuzzConfiguration.seed(base: ScreenFuzzConfiguration.randomBytesSeed, index: index)
            var random = SplitMix64(seed: seed)
            let input = randomBytes(count: FuzzConfiguration.randomInputSize, using: &random)
            let split = Int(random.next() % UInt64(input.count + 1))
            if !check([.bytes(input)], label: "random bytes", seed: seed, index: index, split: split) {
                return
            }
        }
    }

    @Test(arguments: ScreenFuzzConfiguration.grammarRanges)
    func grammarInputsKeepScreenInvariants(indices: Range<Int>) {
        for index in indices {
            let seed = FuzzConfiguration.seed(base: ScreenFuzzConfiguration.grammarSeed, index: index)
            var generator = ScreenGrammarGenerator(seed: seed)
            let steps = generator.makeSteps()
            let split = generator.grammar.int(0 ... steps.reduce(0) { $0 + $1.byteCount })
            if !check(steps, label: "grammar", seed: seed, index: index, split: split) {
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

    /// Returns false (after recording the issue) when an invariant fails.
    private func check(_ steps: [ScreenFuzzStep], label: String, seed: UInt64, index: Int, split: Int) -> Bool {
        let size = ScreenFuzzConfiguration.size(forIndex: index)
        let violation = ScreenFuzzInvariants.check(steps, columns: size.columns, rows: size.rows, splitOffset: split)
        #expect(
            violation == nil,
            "\(label): seed \(seed) index \(index) size \(size.columns)x\(size.rows) split \(split): \(violation ?? "")"
        )
        return violation == nil
    }

    /// Fills `count` bytes from whole generator outputs (eight bytes each, `count` must be a multiple of eight).
    private func randomBytes(count: Int, using random: inout SplitMix64) -> [UInt8] {
        let words = (0 ..< count / MemoryLayout<UInt64>.size).map { _ in random.next() }
        return words.withUnsafeBytes { Array($0) }
    }
}
