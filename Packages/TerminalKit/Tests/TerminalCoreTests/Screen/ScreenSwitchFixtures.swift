/// Alternate screen and reset fixtures (brief T4 round B items 6–7): modes 47, 1047, 1048, 1049; RIS, DECSTR and
/// DECALN. Written by us from xterm `ctlseqs` and the VT510 manual.
enum ScreenSwitchFixtures {
    private typealias Input = ScreenInput

    static let all: [ScreenFixture] = alternate + resets

    /// 5 × 3 screens.
    static let alternate: [ScreenFixture] = [
        // The alternate screen keeps `X` across a switch back and forth: 47 never clears.
        ScreenFixture("alt-47-does-not-clear", columns: 5, rows: 3, [
            Input.text("ab"), Input.csi("?47h"), Input.text("X"), Input.csi("?47l"), Input.text("c"),
            Input.csi("?47h"), Input.text("Y"),
        ]),
        ScreenFixture("alt-47-normal-screen-untouched", columns: 5, rows: 3, [
            Input.text("ab"), Input.csi("?47h"), Input.text("X"), Input.csi("?47l"), Input.text("c"),
        ]),
        ScreenFixture("alt-1047-clears-on-reset", columns: 5, rows: 3, [
            Input.text("ab"), Input.csi("?1047h"), Input.text("X"), Input.csi("?1047l"), Input.csi("?1047h"),
        ]),
        ScreenFixture("alt-1048-saves-and-restores-cursor", columns: 5, rows: 3, [
            Input.csi("2;3H"), Input.csi("?1048h"), Input.csi("3;1H"), Input.text("x"), Input.csi("?1048l"),
            Input.text("y"),
        ]),
        ScreenFixture("alt-1049-restores-normal-screen-and-cursor", columns: 5, rows: 3, [
            Input.text("abc"), Input.crlf, Input.text("de"), Input.csi("?1049h"), Input.text("ALT"),
            Input.csi("3;1H"), Input.text("Z"), Input.csi("?1049l"), Input.text("f"),
        ]),
        ScreenFixture("alt-1049-clears-alternate-on-set", columns: 5, rows: 3, [
            Input.text("ab"), Input.csi("?1049h"), Input.text("X"), Input.csi("?1049l"), Input.csi("?1049h"),
        ]),
        ScreenFixture("alt-1049-set-twice-does-nothing", columns: 5, rows: 3, [
            Input.text("ab"), Input.csi("?1049h"), Input.text("X"), Input.csi("?1049h"), Input.text("Y"),
        ]),
    ]

    static let resets: [ScreenFixture] = [
        // After RIS: normal screen, power-on modes and charsets, full region, default tab stops, nothing saved.
        ScreenFixture("ris-power-on-state", columns: 12, rows: 3, [
            Input.text("normal"), Input.csi("2;2H"), Input.esc("7"), Input.csi("2;3r"), Input.csi("?6h"),
            Input.csi("?7l"), Input.csi("4h"), Input.csi("20h"), Input.csi("?25l"), Input.esc("(0"), Input.so,
            Input.csi("3g"), Input.csi("?1049h"), Input.text("alt"), Input.esc("c"),
            Input.csi("3;5H"), Input.esc("8"), Input.text("r"), Input.ht, Input.text("t"),
        ]),
        ScreenFixture("decstr-keeps-text", columns: 4, rows: 3, [
            Input.text("abc"), Input.crlf, Input.text("def"), Input.csi("1;2r"), Input.csi("?6h"), Input.csi("4h"),
            Input.csi("?25l"), Input.esc("(0"), Input.so, Input.csi("2;2H"), Input.esc("7"), Input.csi("!p"),
        ]),
        ScreenFixture("decstr-resets-saved-cursor", columns: 4, rows: 3, [
            Input.text("abc"), Input.csi("2;2H"), Input.esc("7"), Input.csi("!p"), Input.esc("8"), Input.text("Z"),
        ]),
        ScreenFixture("decaln-fills-with-e", columns: 4, rows: 3, [
            Input.text("abcde"), Input.csi("2;3r"), Input.csi("3;3H"), Input.esc("#8"),
        ]),
    ]
}
