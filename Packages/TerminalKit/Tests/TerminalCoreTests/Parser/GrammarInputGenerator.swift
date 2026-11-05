import TerminalCore

/// Builds random parser inputs from the sequence grammar (spec "Test strategy" D): CSI with random parameters,
/// sub-parameters, markers, intermediates and finals; OSC/DCS of random length up to and over the limits; valid and
/// invalid UTF-8 fragments; CAN/SUB, C0 and stray ESC.
struct GrammarInputGenerator {
    enum Constants {
        static let maxFragments = 24
        static let maxTextLength = 32
        static let maxHeaderParameters = TerminalLimits.maxParameters + 8
        static let maxHeaderIntermediates = TerminalLimits.maxIntermediates + 2
        static let shortStringLength = 64
        /// Long strings land within this many bytes of the limit, on either side.
        static let limitMargin = 8
        static let percent = 100
    }

    /// Well-formed scalars in several scripts, including combining marks and emoji.
    static let validText: [String] = ["a", "Z", "~", "é", "ế", "e\u{302}\u{301}", "Việt", "中文", "😀", "👍🏽", "\u{A0}"]
    /// Ill-formed or C1 fragments (Unicode ch. 3 cases and decoded C1 code points).
    static let invalidUTF8: [[UInt8]] = [
        [0x80], [0xBF], [0xC0, 0x80], [0xC1, 0xBF], [0xE0, 0x80, 0x80], [0xED, 0xA0, 0x80], [0xF4, 0x90, 0x80, 0x80],
        [0xF5], [0xFF], [0xE1, 0x80], [0xF0, 0x9F, 0x98], [0xC2], [0xC2, 0x9B], [0xC2, 0x90], [0xC2, 0x9D],
    ]

    var random: SplitMix64

    init(seed: UInt64) {
        random = SplitMix64(seed: seed)
    }

    mutating func makeInput() -> [UInt8] {
        var input: [UInt8] = []
        for _ in 0 ..< int(1 ... Constants.maxFragments) {
            input += fragment()
        }
        return input
    }

    private mutating func fragment() -> [UInt8] {
        switch int(0 ... 11) {
        case 0: asciiText()
        case 1: Array(pick(Self.validText).utf8)
        case 2: pick(Self.invalidUTF8)
        case 3: [UInt8(int(0 ... 0x1F))]
        case 4: [chance(50) ? FixtureBytes.can[0] : FixtureBytes.sub[0]]
        case 5: FixtureBytes.esc
        case 6: escSequence()
        case 7, 8: FixtureBytes.csi + header(finalRange: 0x40 ... 0x7E)
        case 9: osc()
        case 10: FixtureBytes.dcs + header(finalRange: 0x40 ... 0x7E)
            + stringBody(limit: TerminalLimits.maxDCSPayloadBytes) + terminator()
        default: pick([FixtureBytes.sos, FixtureBytes.pm, FixtureBytes.apc])
            + stringBody(limit: Constants.shortStringLength) + terminator()
        }
    }

    // MARK: Random helpers

    /// Uses the bounds directly, not `range.count`: that is an unspecialised generic call per random byte in a
    /// debug build. Same value as `range.count` for every range used here.
    mutating func int(_ range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(random.next() % UInt64(range.upperBound - range.lowerBound + 1))
    }

    mutating func chance(_ percent: Int) -> Bool {
        int(0 ... Constants.percent - 1) < percent
    }

    mutating func pick<Element>(_ elements: [Element]) -> Element {
        elements[int(0 ... elements.count - 1)]
    }

    mutating func byte(in range: ClosedRange<UInt8>) -> UInt8 {
        UInt8(int(Int(range.lowerBound) ... Int(range.upperBound)))
    }

    private mutating func asciiText() -> [UInt8] {
        (0 ..< int(1 ... Constants.maxTextLength)).map { _ in byte(in: 0x20 ... 0x7E) }
    }
}
