import Testing

struct SplitMix64Tests {
    private enum Constants {
        /// Reference outputs of SplitMix64 for seed 0.
        static let seedZeroOutputs: [UInt64] = [0xE220_A839_7B1D_CDAF, 0x6E78_9E6A_A1B9_65F4, 0x06C4_5D18_8009_454F]
        static let sequenceLength = 64
        static let seed: UInt64 = 0xC0FF_EE12_3456_789A
        static let otherSeed: UInt64 = 1
    }

    private func outputs(seed: UInt64, count: Int) -> [UInt64] {
        var generator = SplitMix64(seed: seed)
        return (0 ..< count).map { _ in generator.next() }
    }

    @Test func seedZeroMatchesReferenceOutputs() {
        let actual = outputs(seed: 0, count: Constants.seedZeroOutputs.count)
        #expect(actual == Constants.seedZeroOutputs)
    }

    @Test func sameSeedGivesSameSequence() {
        let first = outputs(seed: Constants.seed, count: Constants.sequenceLength)
        let second = outputs(seed: Constants.seed, count: Constants.sequenceLength)
        #expect(first == second)
        #expect(Set(first).count == Constants.sequenceLength)
    }

    @Test func differentSeedsGiveDifferentFirstValues() {
        let first = outputs(seed: Constants.seed, count: 1)
        let other = outputs(seed: Constants.otherSeed, count: 1)
        let zero = outputs(seed: 0, count: 1)
        #expect(first != other)
        #expect(first != zero)
        #expect(other != zero)
    }
}
