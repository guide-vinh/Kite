/// SGR fixtures (brief T6 item 3, TE-SEQ-22), written by us from ECMA-48 §8.3.117, xterm `ctlseqs` "SGR" and
/// ITU T.416. Each prints one letter per attribute so the golden's `styles` line shows what each SGR set.
enum SGRFixtures {
    private typealias Input = ScreenInput

    static let all: [ScreenFixture] = attributes + colors + extended + malformed

    /// `CSI <parameters> m` followed by `letter`.
    private static func styled(_ parameters: String, _ letter: String) -> [UInt8] {
        Input.csi(parameters + "m") + Input.text(letter)
    }

    static let attributes: [ScreenFixture] = [
        // 1 2 3 4 5 6 7 8 9 21 53, each alone after a reset.
        ScreenFixture("sgr-attributes-set", columns: 12, rows: 1, [
            styled("1", "a"), styled("0;2", "b"), styled("0;3", "c"), styled("0;4", "d"), styled("0;5", "e"),
            styled("0;6", "f"), styled("0;7", "g"), styled("0;8", "h"), styled("0;9", "i"), styled("0;21", "j"),
            styled("0;53", "k"),
        ]),
        // Everything on, then 22 23 24 25 27 28 29 55 one after the other.
        ScreenFixture("sgr-attributes-reset", columns: 10, rows: 1, [
            styled("1;2;3;4;5;7;8;9;53", "a"), styled("22", "b"), styled("23", "c"), styled("24", "d"),
            styled("25", "e"), styled("27", "f"), styled("28", "g"), styled("29", "h"), styled("55", "i"),
        ]),
        // 4:0 … 4:5, then 4:9 (ignored: the dashed underline stays) and 4: (empty = 0 = none).
        ScreenFixture("sgr-underline-sub-styles", columns: 10, rows: 1, [
            styled("4:1", "a"), styled("4:2", "b"), styled("4:3", "c"), styled("4:4", "d"), styled("4:5", "e"),
            styled("4:9", "f"), styled("4:0", "g"), styled("4", "h"), styled("4:", "i"),
        ]),
        ScreenFixture("sgr-curly-with-underline-color", columns: 6, rows: 1, [
            styled("4:3;58:5:4", "a"), styled("59", "b"), styled("24", "c"),
        ]),
        // A wide character takes the style on both cells.
        ScreenFixture("sgr-wide-character-run", columns: 6, rows: 1, [styled("7", "中"), styled("27", "x")]),
        // A colon sub-parameter on a plain code is ignored; the code applies.
        ScreenFixture("sgr-sub-parameter-on-plain-code", columns: 4, rows: 1, [styled("1:2", "a")]),
    ]

    /// Every code of a colour range (one letter each), then the range's default code.
    private static func colorRange(_ name: String, first: Int, defaultCode: Int) -> ScreenFixture {
        let letters = Array("abcdefgh")
        let parts = (0 ..< letters.count).map { styled(String(first + $0), String(letters[$0])) }
        return ScreenFixture(name, columns: 10, rows: 1, parts + [styled(String(defaultCode), "z")])
    }

    static let colors: [ScreenFixture] = [
        colorRange("sgr-foreground-30-37", first: 30, defaultCode: 39),
        colorRange("sgr-foreground-90-97", first: 90, defaultCode: 39),
        colorRange("sgr-background-40-47", first: 40, defaultCode: 49),
        colorRange("sgr-background-100-107", first: 100, defaultCode: 49),
    ]

    static let extended: [ScreenFixture] = [
        ScreenFixture("sgr-256-semicolon", columns: 6, rows: 1, [styled("38;5;196", "a"), styled("48;5;21", "b")]),
        ScreenFixture("sgr-truecolor-semicolon", columns: 6, rows: 1, [styled("38;2;255;0;128", "a")]),
        ScreenFixture("sgr-underline-color-semicolon-rgb", columns: 6, rows: 1, [styled("4;58;2;1;2;3", "a")]),
        ScreenFixture("sgr-truecolor-colon-empty-color-space", columns: 6, rows: 1, [styled("38:2::1:2:3", "a")]),
        ScreenFixture("sgr-truecolor-colon-three-values", columns: 6, rows: 1, [styled("38:2:1:2:3", "a")]),
        ScreenFixture(
            "sgr-truecolor-colon-color-space",
            columns: 6,
            rows: 1,
            [styled("38:2:0:1:2:3", "a"), styled("48:2::4:5:6", "b")]
        ),
        ScreenFixture("sgr-256-colon", columns: 6, rows: 1, [styled("38:5:208", "a")]),
    ]

    static let malformed: [ScreenFixture] = [
        // 256 is out of range: no colour, but it is still taken, so the 1 after it is bold.
        ScreenFixture("sgr-value-256-ignored", columns: 6, rows: 1, [
            styled("38;5;256;1", "a"), styled("0;48:5:256;3", "b"),
        ]),
        // `38;5` at the end: no colour; the bold before it applies.
        ScreenFixture("sgr-38-5-truncated", columns: 6, rows: 1, [styled("1;38;5", "a"), styled("0;48;2;1;2", "b")]),
        // Unknown kind 7: only the kind is taken, so the 1 after it is bold.
        ScreenFixture("sgr-unknown-kind-takes-kind-only", columns: 6, rows: 1, [styled("38;7;1", "a")]),
        ScreenFixture("sgr-unknown-numbers-ignored", columns: 6, rows: 1, [styled("1;99;31;1000;60", "a")]),
        ScreenFixture("sgr-empty-is-reset", columns: 6, rows: 1, [styled("1;31", "a"), styled("", "b")]),
        ScreenFixture(
            "sgr-empty-in-the-middle-resets",
            columns: 6,
            rows: 1,
            [styled("1;31", "a"), styled("1;;3", "b")]
        ),
        // Not SGR: a private marker or an intermediate; the style stays default.
        ScreenFixture("sgr-with-marker-or-intermediate-not-sgr", columns: 6, rows: 1, [
            styled(">4;1", "a"), styled("1 ", "b"),
        ]),
        // SGR after the last column keeps the pending wrap: `d` goes to the next row.
        ScreenFixture("sgr-keeps-pending-wrap", columns: 3, rows: 2, [Input.text("abc"), styled("31", "d")]),
    ]
}
