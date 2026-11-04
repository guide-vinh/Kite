import Testing

/// TE-PAR-08: bounded fuzzing in `make test`. Every input is checked against `FuzzInvariants`; a failure names the
/// seed and index so it can be replayed with `SplitMix64(seed:)`. Each test runs once per index range of
/// `FuzzConfiguration.inputRanges` (in parallel); together the ranges cover every input index.
struct ParserFuzzTests {
    @Test(arguments: FuzzConfiguration.inputRanges)
    func randomBytesKeepInvariants(indices: Range<Int>) {
        let base = FuzzConfiguration.randomBytesSeed
        for index in indices {
            let seed = FuzzConfiguration.seed(base: base, index: index)
            var random = SplitMix64(seed: seed)
            let input = randomBytes(count: FuzzConfiguration.randomInputSize, using: &random)
            let split = Int(random.next() % UInt64(input.count + 1))
            let violation = FuzzInvariants.check(input, splitOffset: split)
            #expect(violation == nil, "random bytes: seed \(seed) index \(index) split \(split): \(violation ?? "")")
            if violation != nil {
                return
            }
        }
    }

    @Test(arguments: FuzzConfiguration.inputRanges)
    func grammarInputsKeepInvariants(indices: Range<Int>) {
        let base = FuzzConfiguration.grammarSeed
        for index in indices {
            let seed = FuzzConfiguration.seed(base: base, index: index)
            var generator = GrammarInputGenerator(seed: seed)
            let input = generator.makeInput()
            let split = generator.int(0 ... input.count)
            let violation = FuzzInvariants.check(input, splitOffset: split)
            #expect(violation == nil, "grammar: seed \(seed) index \(index) split \(split): \(violation ?? "")")
            if violation != nil {
                return
            }
        }
    }

    /// The parallel ranges must cover every input index exactly once, in order, or inputs would be lost.
    @Test func inputRangesCoverEveryIndexOnce() {
        let ranges = FuzzConfiguration.inputRanges
        #expect(ranges.count == FuzzConfiguration.rangeCount)
        #expect(Array(ranges.joined()) == Array(0 ..< FuzzConfiguration.iterations))
        #expect(ranges.allSatisfy { !$0.isEmpty })
    }

    /// Fills `count` bytes from whole generator outputs (eight bytes each, `count` must be a multiple of eight).
    private func randomBytes(count: Int, using random: inout SplitMix64) -> [UInt8] {
        let words = (0 ..< count / MemoryLayout<UInt64>.size).map { _ in random.next() }
        return words.withUnsafeBytes { Array($0) }
    }
}
