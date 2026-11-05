/// Background-colour erase fixtures (brief T6 item 5, xterm behaviour): after `CSI 1;4;41m` (bold, underline, red
/// background), every cell an erase, insert, delete or scroll blanks carries only `bg=idx(1)`; DECALN fills with
/// the default style. Screens are 6 × 3, filled with `abcdef` / `ghijkl` / `mnopqr` in the default style first.
enum BCEFixtures {
    private typealias Input = ScreenInput

    static let all: [ScreenFixture] = [
        fixture("bce-el", Input.csi("1;3H"), Input.csi("K")),
        fixture("bce-ed", Input.csi("2;3H"), Input.csi("J")),
        fixture("bce-ech", Input.csi("1;2H"), Input.csi("2X")),
        fixture("bce-ich", Input.csi("1;2H"), Input.csi("2@")),
        fixture("bce-dch", Input.csi("1;2H"), Input.csi("2P")),
        fixture("bce-il", Input.csi("2;1H"), Input.csi("L")),
        fixture("bce-dl", Input.csi("2;1H"), Input.csi("M")),
        fixture("bce-su", [], Input.csi("S")),
        fixture("bce-sd", [], Input.csi("T")),
        fixture("bce-lf-scroll-in", Input.csi("3;1H"), Input.lf),
        fixture("bce-ri-scroll-in", Input.csi("1;1H"), Input.esc("M")),
        // IRM: the inserted blank is overwritten by the character, which has the full style.
        fixture("bce-irm-insert", Input.csi("1;2H") + Input.csi("4h"), Input.text("x")),
        fixture("bce-decaln-default-style", [], Input.esc("#8")),
        // The default background erases with the default style even when other attributes are set.
        ScreenFixture("bce-default-background-erases-default", columns: 6, rows: 3, [
            filled, Input.csi("1;4m"), Input.csi("1;3H"), Input.csi("K"),
        ]),
    ]

    private static let filled = Input.text("abcdef") + Input.text("ghijkl") + Input.text("mnopqr")

    private static func fixture(_ name: String, _ position: [UInt8], _ operation: [UInt8]) -> ScreenFixture {
        ScreenFixture(name, columns: 6, rows: 3, [filled, position, Input.csi("1;4;41m"), operation])
    }
}
