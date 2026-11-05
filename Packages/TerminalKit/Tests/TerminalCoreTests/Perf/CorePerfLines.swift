/// Mixed output lines of a known width for the headless reflow and find measurements (brief T17 M6, M9), from a
/// seed: ASCII words, Vietnamese in NFC and in NFD, CJK, emoji and SGR colour changes (16, 256, truecolor). Every
/// line ends with SGR 0 and CR LF; a line wider than the screen soft-wraps.
struct CorePerfLines {
    /// Tokens and the columns each takes.
    private static let tokens: [(text: String, width: Int)] = [
        ("terminal", 8), ("render", 6), ("scrollback", 10), ("swift", 5), ("frame", 5), ("cursor", 6),
        ("Vi\u{1EC7}t", 4), ("Vi\u{65}\u{323}\u{302}t", 4), ("Ti\u{1EBF}ng", 5), ("\u{4E2D}\u{6587}", 4),
        ("\u{1F600}", 2), ("0x7F", 4), ("->", 2),
    ]
    private static let colours = ["31", "32", "1;34", "38;5;208", "38;2;12;200;99", "48;2;40;40;90", "4"]
    private static let filler = UInt8(ascii: "x")
    private static let space = UInt8(ascii: " ")
    /// One token in this many is preceded by a colour change.
    private static let colourOdds: UInt64 = 3
    private static let reset = Array("\u{1B}[0m\r\n".utf8)

    private var random: SplitMix64

    init(seed: UInt64) {
        random = SplitMix64(seed: seed)
    }

    /// A random width in `range`.
    mutating func width(in range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(random.next() % UInt64(range.count))
    }

    /// One line of exactly `columns` columns; `needle` (ASCII) is written first when given.
    mutating func line(columns: Int, needle: String? = nil) -> [UInt8] {
        var bytes: [UInt8] = []
        var used = 0
        if let needle {
            bytes += Array(needle.utf8) + [Self.space]
            used = needle.utf8.count + 1
        }
        while true {
            let token = Self.tokens[Int(random.next() % UInt64(Self.tokens.count))]
            guard used + token.width + 1 <= columns else {
                break
            }
            if random.next() % Self.colourOdds == 0 {
                let colour = Self.colours[Int(random.next() % UInt64(Self.colours.count))]
                bytes += Array("\u{1B}[\(colour)m".utf8)
            }
            bytes += Array(token.text.utf8) + [Self.space]
            used += token.width + 1
        }
        bytes += [UInt8](repeating: Self.filler, count: max(columns - used, 0))
        return bytes + Self.reset
    }
}
