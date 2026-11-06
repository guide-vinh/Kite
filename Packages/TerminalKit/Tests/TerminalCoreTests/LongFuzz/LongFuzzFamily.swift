/// The input families of the long fuzz run (`make fuzz-terminal`, brief T18 A). Each family is a bounded fuzz test's
/// per-index check: input `i` of a family uses `FuzzConfiguration.seed(base: baseSeed, index: i)`, the same base seed
/// as the bounded test, so input `i` is the same in `make test`, in the long run and in a replay.
enum LongFuzzFamily: String, CaseIterable, Sendable {
    case parserRandom = "parser-random"
    case parserGrammar = "parser-grammar"
    case screenRandom = "screen-random"
    case screenGrammar = "screen-grammar"
    case scrollback
    case reflowStructure = "reflow-structure"
    case reflowText = "reflow-text"
    case reflowRoundTrip = "reflow-round-trip"
    case mouse

    /// The bounded test's base seed.
    var baseSeed: UInt64 {
        switch self {
        case .parserRandom: FuzzConfiguration.randomBytesSeed
        case .parserGrammar: FuzzConfiguration.grammarSeed
        case .screenRandom: ScreenFuzzConfiguration.randomBytesSeed
        case .screenGrammar: ScreenFuzzConfiguration.grammarSeed
        case .scrollback: ScrollbackFuzzTests.seed
        case .reflowStructure: ReflowFuzzConfiguration.structureSeed
        case .reflowText: ReflowFuzzConfiguration.textSeed
        case .reflowRoundTrip: ReflowFuzzConfiguration.roundTripSeed
        case .mouse: MouseEncoderFuzzTests.seed
        }
    }

    /// The seed of input `index`.
    func seed(index: Int) -> UInt64 {
        FuzzConfiguration.seed(base: baseSeed, index: index)
    }

    /// Runs input `index` through the bounded test's check: its first violation, or `nil`.
    func violation(index: Int) -> String? {
        switch self {
        case .parserRandom: ParserFuzzTests.randomBytesViolation(index: index)
        case .parserGrammar: ParserFuzzTests.grammarViolation(index: index)
        case .screenRandom: ScreenFuzzTests.randomBytesViolation(index: index)
        case .screenGrammar: ScreenFuzzTests.grammarViolation(index: index)
        case .scrollback: ScrollbackFuzzTests.violation(index: index)
        case .reflowStructure: ReflowFuzzTests.structureViolation(index: index)
        case .reflowText: ReflowFuzzTests.textViolation(index: index)
        case .reflowRoundTrip: ReflowFuzzTests.roundTripViolation(index: index)
        case .mouse: MouseEncoderFuzzTests.violation(index: index)
        }
    }
}
