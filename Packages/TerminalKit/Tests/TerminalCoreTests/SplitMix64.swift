/// Seeded pseudo-random generator for reproducible fuzz tests.
///
/// The public-domain SplitMix64 algorithm (Steele, Lea, Flood 2014), written from its published description:
/// the state advances by the golden-ratio increment and each output is the state run through a mixing function.
struct SplitMix64: RandomNumberGenerator {
    private enum Constants {
        static let increment: UInt64 = 0x9E37_79B9_7F4A_7C15
        static let firstMultiplier: UInt64 = 0xBF58_476D_1CE4_E5B9
        static let secondMultiplier: UInt64 = 0x94D0_49BB_1331_11EB
        static let firstShift: UInt64 = 30
        static let secondShift: UInt64 = 27
        static let finalShift: UInt64 = 31
    }

    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= Constants.increment
        var mixed = state
        mixed = (mixed ^ (mixed >> Constants.firstShift)) &* Constants.firstMultiplier
        mixed = (mixed ^ (mixed >> Constants.secondShift)) &* Constants.secondMultiplier
        return mixed ^ (mixed >> Constants.finalShift)
    }
}
