import Testing

/// TE-PAR-08: bounded fuzzing in `make test`. Every input is checked against `FuzzInvariants`; a failure names the
/// seed and index so it can be replayed (`make fuzz-terminal-replay FUZZ_REPLAY=parser-random:<index>`). Each test
/// runs once per index range of `FuzzConfiguration.inputRanges` (in parallel); together the ranges cover every input
/// index. The long run (`LongFuzzTests`) calls the same per-index checks.
struct ParserFuzzTests {
    @Test(arguments: FuzzConfiguration.inputRanges)
    func randomBytesKeepInvariants(indices: Range<Int>) {
        for index in indices {
            let violation = Self.randomBytesViolation(index: index)
            #expect(violation == nil, "random bytes: \(violation ?? "")")
            if violation != nil {
                return
            }
        }
    }

    @Test(arguments: FuzzConfiguration.inputRanges)
    func grammarInputsKeepInvariants(indices: Range<Int>) {
        for index in indices {
            let violation = Self.grammarViolation(index: index)
            #expect(violation == nil, "grammar: \(violation ?? "")")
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

    /// Random-bytes input `index` (seed `seed(base: randomBytesSeed, index:)`): its first violation, or `nil`.
    static func randomBytesViolation(index: Int) -> String? {
        let seed = FuzzConfiguration.seed(base: FuzzConfiguration.randomBytesSeed, index: index)
        var random = SplitMix64(seed: seed)
        let input = randomBytes(count: FuzzConfiguration.randomInputSize, using: &random)
        let split = Int(random.next() % UInt64(input.count + 1))
        return FuzzInvariants.check(input, splitOffset: split)
            .map { "seed \(seed) index \(index) split \(split): \($0)" }
    }

    /// Grammar input `index` (seed `seed(base: grammarSeed, index:)`): its first violation, or `nil`.
    static func grammarViolation(index: Int) -> String? {
        let seed = FuzzConfiguration.seed(base: FuzzConfiguration.grammarSeed, index: index)
        var generator = GrammarInputGenerator(seed: seed)
        let input = generator.makeInput()
        let split = generator.int(0 ... input.count)
        return FuzzInvariants.check(input, splitOffset: split)
            .map { "seed \(seed) index \(index) split \(split): \($0)" }
    }

    /// Fills `count` bytes from whole generator outputs (eight bytes each, `count` must be a multiple of eight).
    static func randomBytes(count: Int, using random: inout SplitMix64) -> [UInt8] {
        let words = (0 ..< count / MemoryLayout<UInt64>.size).map { _ in random.next() }
        return words.withUnsafeBytes { Array($0) }
    }
}
