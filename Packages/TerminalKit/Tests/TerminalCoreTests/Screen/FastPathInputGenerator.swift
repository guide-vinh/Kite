/// Random terminal input for the fast-path differential tests (round B1 of brief T17): printable ASCII runs of every
/// length around the row width, mixed with what can change how such a run prints — controls, SGR (also with a
/// background, for background-colour erase), autowrap and insert mode, DEC Special Graphics, ZWJ and combining marks
/// right before ASCII, wide characters that ASCII cuts, cursor moves onto wide tails, REP, OSC 8 links, partial and
/// invalid UTF-8, DEL, CAN, scroll regions, the alternate screen and erase/insert/delete. Written for these tests from
/// ECMA-48, DEC and Unicode; nothing is copied from another project.
struct FastPathInputGenerator {
    enum Constants {
        static let minTokens = 4
        static let maxTokens = 28
        /// Inputs stop growing past this many bytes: the every-split test costs the square of the length.
        static let maxBytes = 300
        /// ASCII runs reach a bit past twice the row width, so one run wraps more than once.
        static let extraRunLength = 3
        static let maxPosition = 8
        static let printableFirst: UInt8 = 0x20
        static let printableLast: UInt8 = 0x7E
        static let colourValues: UInt64 = 256
        static let tokenKinds: UInt64 = 24
    }

    private var random: SplitMix64
    private let columns: Int

    init(seed: UInt64, columns: Int) {
        random = SplitMix64(seed: seed)
        self.columns = columns
    }

    mutating func makeInput() -> [UInt8] {
        let count = int(Constants.minTokens ... Constants.maxTokens)
        var bytes: [UInt8] = []
        for _ in 0 ..< count where bytes.count < Constants.maxBytes {
            bytes += token()
        }
        return bytes
    }

    private mutating func token() -> [UInt8] {
        switch random.next() % Constants.tokenKinds {
        case 0 ... 5: asciiRun()
        case 6: pick([ScreenInput.cr, ScreenInput.lf, ScreenInput.crlf, ScreenInput.bs, ScreenInput.ht])
        case 7: ScreenInput.csi(sgr())
        case 8: ScreenInput.csi(pick(["?7l", "?7h", "4h", "4l"]))
        case 9: pick([
                ScreenInput.esc("(0"),
                ScreenInput.esc("(B"),
                ScreenInput.esc(")0"),
                ScreenInput.so,
                ScreenInput.si,
            ])
        case 10: ScreenInput.text("\u{200D}") + asciiRun()
        case 11: asciiRun() + ScreenInput.text(pick(["\u{301}", "\u{302}\u{323}", "\u{200D}"]))
        case 12: ScreenInput.text(pick(["中", "文字", "😀", "👍🏽", "한"]))
        case 13: ScreenInput.csi("\(position());\(position())H")
        case 14: asciiRun() + ScreenInput.csi("\(int(0 ... Constants.maxPosition))b")
        case 15: link()
        case 16: [pick([0xE4, 0xC3, 0xF0, 0x80, 0xFF, 0xC2])] + asciiRun()
        case 17: asciiRun() + [pick([0x7F, 0x18, 0x1A, 0x07])] + asciiRun()
        case 18: ScreenInput.csi(pick(["2;3r", "r", "1;2r"]))
        case 19: ScreenInput.csi(pick(["?1049h", "?1049l", "?47h", "?47l"]))
        case 20: ScreenInput.csi("\(int(0 ... 3))\(pick(["@", "P", "X", "K", "J", "L", "M"]))")
        case 21: ScreenInput.esc(pick(["7", "8", "D", "E", "M"]))
        case 22: ScreenInput.csi("\(int(0 ... 3))\(pick(["S", "T"]))")
        default: ScreenInput.text("\u{C2}\u{85}") + asciiRun()
        }
    }

    private mutating func asciiRun() -> [UInt8] {
        let length = int(1 ... columns * 2 + Constants.extraRunLength)
        return (0 ..< length).map { _ in
            Constants
                .printableFirst + UInt8(random.next() % UInt64(Constants.printableLast - Constants.printableFirst + 1))
        }
    }

    private mutating func sgr() -> String {
        let value = random.next() % Constants.colourValues
        return pick(["m", "0m", "31m", "41m", "1;4m", "38;5;\(value)m", "48;5;\(value)m", "38;2;\(value);1;2m",
                     "48;2;1;\(value);3m", "7m", "49m"])
    }

    private mutating func link() -> [UInt8] {
        let open = FixtureBytes.osc + ScreenInput.text("8;;https://example.invalid/\(int(0 ... 3))") + FixtureBytes.st
        let close = FixtureBytes.osc + ScreenInput.text("8;;") + FixtureBytes.st
        return open + asciiRun() + (random.next() % 2 == 0 ? close : [])
    }

    private mutating func position() -> Int {
        int(1 ... Constants.maxPosition)
    }

    private mutating func int(_ range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(random.next() % UInt64(range.count))
    }

    private mutating func pick<Element>(_ elements: [Element]) -> Element {
        elements[Int(random.next() % UInt64(elements.count))]
    }
}
