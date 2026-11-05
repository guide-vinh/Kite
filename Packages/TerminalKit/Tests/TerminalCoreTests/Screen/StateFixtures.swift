/// Tab stop, save/restore and charset fixtures (brief T4 round B items 3–5): HTS, TBC 0/3, CHT, CBT; DECSC/DECRC
/// and SCOSC/SCORC; DEC Special Graphics through G0 and G1 with SO/SI. Written by us from the VT100 User Guide,
/// the VT510 manual and xterm `ctlseqs`.
enum StateFixtures {
    private typealias Input = ScreenInput

    static let all: [ScreenFixture] = tabs + saveRestore + charsets

    /// 20 × 2 screens; default stops are at columns 9 and 17.
    static let tabs: [ScreenFixture] = [
        ScreenFixture("hts-sets-stop", columns: 20, rows: 2, [
            Input.csi("4G"), Input.esc("H"), Input.cr, Input.ht, Input.text("a"), Input.ht, Input.text("b"),
        ]),
        ScreenFixture("tbc-0-clears-stop-at-cursor", columns: 20, rows: 2, [
            Input.csi("9G"), Input.csi("g"), Input.cr, Input.ht, Input.text("a"),
            Input.csi("2;17H"), Input.csi("0g"), Input.cr, Input.ht, Input.text("b"),
        ]),
        ScreenFixture("tbc-3-clears-all", columns: 20, rows: 2, [Input.csi("3g"), Input.ht, Input.text("a")]),
        ScreenFixture("tbc-unknown-selector-ignored", columns: 20, rows: 2, [
            Input.csi("2g"), Input.ht, Input.text("a"),
        ]),
        ScreenFixture("cht-forward-and-clamp", columns: 20, rows: 2, [
            Input.csi("2I"), Input.text("a"), Input.csi("9I"), Input.text("b"),
        ]),
        ScreenFixture("cbt-backward-and-clamp", columns: 20, rows: 2, [
            Input.csi("19G"), Input.csi("Z"), Input.text("a"), Input.csi("19G"), Input.csi("2Z"), Input.text("b"),
            Input.csi("99Z"), Input.text("c"),
        ]),
    ]

    /// 6 × 3 screens.
    static let saveRestore: [ScreenFixture] = [
        ScreenFixture("decsc-decrc-position-and-charsets", columns: 6, rows: 3, [
            Input.csi("2;3H"), Input.esc(")0"), Input.so, Input.esc("7"),
            Input.csi("3;6H"), Input.si, Input.esc("(0"), Input.esc(")B"), Input.esc("8"), Input.text("q"),
        ]),
        ScreenFixture("decsc-decrc-pending-wrap", columns: 6, rows: 3, [
            Input.text("abcdef"), Input.esc("7"), Input.csi("3;1H"), Input.text("x"), Input.esc("8"), Input.text("y"),
        ]),
        ScreenFixture("decsc-saves-decom-not-decawm", columns: 6, rows: 3, [
            Input.csi("?6h"), Input.csi("2;2H"), Input.esc("7"), Input.csi("?6l"), Input.csi("?7l"), Input.esc("8"),
        ]),
        ScreenFixture("decrc-without-save-homes", columns: 6, rows: 3, [
            Input.csi("?6h"), Input.esc("(0"), Input.so, Input.csi("3;3H"), Input.esc("8"), Input.text("x"),
        ]),
        ScreenFixture("scosc-scorc", columns: 6, rows: 3, [
            Input.csi("2;4H"), Input.csi("s"), Input.csi("1;1H"), Input.text("a"), Input.csi("u"), Input.text("b"),
        ]),
        ScreenFixture("csi-1-u-is-not-scorc", columns: 6, rows: 3, [
            Input.csi("2;4H"), Input.csi("s"), Input.csi("1;1H"), Input.text("a"), Input.csi("1u"), Input.text("b"),
        ]),
    ]

    static let charsets: [ScreenFixture] = [
        ScreenFixture("dec-graphics-lqk", columns: 8, rows: 1, [
            Input.esc("(0"), Input.text("lqk"), Input.esc("(B"), Input.text("lqk"),
        ]),
        ScreenFixture("dec-graphics-g1-with-so-si", columns: 8, rows: 1, [
            Input.esc(")0"), Input.text("a"), Input.so, Input.text("lqk"), Input.si, Input.text("x"),
        ]),
        // Every code 0x5F–0x7E, then `A^` (outside the replaced range, printed as ASCII).
        ScreenFixture("dec-graphics-full-table", columns: 40, rows: 1, [
            Input.esc("(0"), Array(UInt8(0x5F) ... 0x7E), Input.text("A^"),
        ]),
        ScreenFixture("unknown-designator-selects-ascii", columns: 8, rows: 1, [
            Input.esc("(0"), Input.esc(")0"), Input.esc("(A"), Input.text("q"),
        ]),
    ]
}
