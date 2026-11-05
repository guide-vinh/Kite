/// Scrollback fixtures (brief T6 item 7, TE-SCR-09, TE-SEQ-04, TE-SEQ-09); every golden includes the scrollback
/// lines (`~|…|`) and their style lines (`styles ~<n>:`). Written by us from xterm `ctlseqs`.
enum ScrollbackFixtures {
    private typealias Input = ScreenInput

    static let all: [ScreenFixture] = entering + notEntering + clearing

    private static func fixture(_ name: String, columns: Int = 6, rows: Int = 3, _ parts: [[UInt8]]) -> ScreenFixture {
        ScreenFixture(name, columns: columns, rows: rows, includeScrollback: true, parts)
    }

    static let entering: [ScreenFixture] = [
        // `ab` then trailing default blanks: stored trimmed as `ab`.
        fixture("scrollback-lf-at-bottom-trims", [
            Input.text("ab"), Input.crlf, Input.text("c"), Input.crlf, Input.text("d"), Input.crlf, Input.text("e"),
        ]),
        // Styled runs, including a trailing blank with a background (not trimmed).
        fixture("scrollback-keeps-style-runs", [
            Input.csi("1;31m"), Input.text("ab"), Input.csi("0m"), Input.text("c"), Input.csi("44m"), Input.text(" "),
            Input.csi("0m"), Input.csi("3;1H"), Input.lf,
        ]),
        // Autowrap at the bottom: the soft-wrapped row enters with its mark.
        fixture("scrollback-soft-wrap-kept", columns: 3, rows: 2, [Input.text("abcdefg")]),
        // A wide character and an NFD cluster are kept whole.
        fixture("scrollback-wide-and-cluster", [
            Input.text("中e\u{302}\u{301}x"), Input.csi("3;1H"), Input.lf, Input.lf, Input.lf,
        ]),
        // SU with the top margin at row 1 and a partial bottom margin still feeds scrollback.
        fixture("scrollback-region-top-at-first-row", rows: 4, [
            Input.numberedRows(4), Input.csi("1;2r"), Input.csi("S"),
        ]),
        fixture("scrollback-su-several-lines", rows: 4, [Input.numberedRows(4), Input.csi("3S")]),
    ]

    static let notEntering: [ScreenFixture] = [
        fixture("scrollback-region-top-below-first-row-adds-none", rows: 4, [
            Input.numberedRows(4), Input.csi("2;4r"), Input.csi("4;1H"), Input.lf, Input.csi("S"),
        ]),
        fixture("scrollback-alternate-screen-adds-none", [
            Input.csi("?1049h"), Input.numberedRows(3), Input.lf, Input.lf, Input.csi("2S"),
        ]),
        fixture("scrollback-il-dl-ri-sd-add-none", [
            Input.numberedRows(3), Input.csi("1;1H"), Input.csi("M"), Input.csi("L"), Input.esc("M"), Input.csi("T"),
        ]),
    ]

    static let clearing: [ScreenFixture] = [
        fixture("scrollback-ed-3-clears-keeps-screen", [
            Input.numberedRows(3), Input.lf, Input.lf, Input.csi("3J"),
        ]),
        fixture("scrollback-ris-clears", [Input.numberedRows(3), Input.lf, Input.lf, Input.esc("c")]),
        fixture("scrollback-decstr-keeps", [Input.numberedRows(3), Input.lf, Input.lf, Input.csi("!p")]),
    ]
}
