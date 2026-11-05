/// Mixed styled terminal lines for the renderer performance test, generated from a seed: words in the 16 ANSI,
/// 256 and truecolor foregrounds and backgrounds, bold / italic / dim / inverse / underline styles, Vietnamese
/// with stacked diacritics, CJK, box drawing and blocks.
struct RenderPerfContent {
    private var random: RenderSplitMix64
    private let columns: Int

    /// Tokens and the columns each takes.
    private static let tokens: [(text: String, width: Int)] = [
        ("render", 6), ("terminal", 8), ("frame", 5), ("glyph", 5), ("cursor", 6), ("swift", 5), ("Kite", 4),
        ("Tiếng", 5), ("Việt", 4), ("Ẫ", 1), ("ữ", 1), ("ộ", 1), ("中文", 4), ("╭──╮", 4), ("│", 1), ("░▒▓█", 4),
        ("0x7F", 4), ("{ }", 3), ("->", 2), ("✻", 1),
    ]
    private static let styles = [
        "0", "1", "3", "1;3", "2", "7", "4", "4:3;58;5;196", "9", "31", "32", "33", "34", "35", "36", "91", "92",
    ]
    private static let colourCount: UInt64 = 256
    private static let channelCount: UInt64 = 256
    /// One token in this many gets a 256-colour, one in this many a truecolor foreground or background.
    private static let extendedColourOdds: UInt64 = 5
    private static let backgroundOdds: UInt64 = 7

    init(seed: UInt64, columns: Int) {
        random = RenderSplitMix64(seed: seed)
        self.columns = columns
    }

    /// One line of output that fills at most `columns` columns, ending with SGR 0 (no line break).
    mutating func nextLine() -> String {
        var line = ""
        var used = 0
        while true {
            let token = Self.tokens[pick(Self.tokens.count)]
            guard used + token.width + 1 <= columns else {
                break
            }
            line += "\u{1B}[\(nextStyle())m\(token.text)\u{1B}[0m "
            used += token.width + 1
        }
        return line
    }

    private mutating func nextStyle() -> String {
        var style = Self.styles[pick(Self.styles.count)]
        if random.next() % Self.extendedColourOdds == 0 {
            style += ";38;5;\(random.next() % Self.colourCount)"
        }
        if random.next() % Self.backgroundOdds == 0 {
            let channels = (0 ..< 3).map { _ in String(random.next() % Self.channelCount) }
            style += ";48;2;" + channels.joined(separator: ";")
        }
        return style
    }

    private mutating func pick(_ count: Int) -> Int {
        Int(random.next() % UInt64(count))
    }
}
