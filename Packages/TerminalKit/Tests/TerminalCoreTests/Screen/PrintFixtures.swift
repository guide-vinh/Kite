/// Print-path fixtures: text, CR/LF, widths, combining marks, ZWJ, wide characters, autowrap, BS, HT, IRM, REP,
/// LNM (brief T4 round A). Every byte stream is written by us from ECMA-48, xterm `ctlseqs` and Unicode.
enum PrintFixtures {
    private typealias Input = ScreenInput

    static let all: [ScreenFixture] = text + widths + wrapping + controls + modes

    static let text: [ScreenFixture] = [
        ScreenFixture("plain-text-cr-lf", columns: 10, rows: 3, [
            Input.text("abc"), Input.crlf, Input.text("defgh"), Input.cr, Input.text("XY"), Input.lf, Input.text("z"),
        ]),
        ScreenFixture("lf-at-bottom-scrolls", columns: 5, rows: 2, [
            Input.text("a"), Input.crlf, Input.text("b"), Input.crlf, Input.text("c"),
        ]),
        // NFD e + U+0302 + U+0301 makes one cell; NFC U+1EBF goes in the next cell. The golden keeps both forms.
        ScreenFixture("nfd-and-nfc-e-circumflex-acute", columns: 6, rows: 1, [
            Input.text("e\u{302}\u{301}"), Input.text("\u{1EBF}"), Input.text("!"),
        ]),
        ScreenFixture("twenty-marks-keep-eight", columns: 4, rows: 1, [
            Input.text("a"), Input.text(String(repeating: "\u{301}", count: 20)), Input.text("b"),
        ]),
        ScreenFixture("mark-at-column-one", columns: 5, rows: 2, [
            Input.text("\u{301}x"), Input.crlf, Input.text("\u{300}\u{301}y"),
        ]),
        ScreenFixture("mark-after-pending-wrap", columns: 3, rows: 2, [Input.text("abc\u{301}d")]),
        ScreenFixture("mark-after-wide-joins-head", columns: 5, rows: 1, [Input.text("中\u{301}a")]),
        // DECAWM off: the cursor stays on the last column, the mark joins the character printed there.
        ScreenFixture("mark-at-last-column-decawm-off", columns: 3, rows: 1, [
            Input.csi("?7l"), Input.text("abcd\u{301}"),
        ]),
        ScreenFixture("mark-after-cursor-move-joins-left-cell", columns: 5, rows: 1, [
            Input.text("ab"), Input.csi("C"), Input.text("\u{301}"),
        ]),
        // MAN ZWJ WOMAN ZWJ GIRL: one wide pair.
        ScreenFixture("zwj-family-one-wide-cell", columns: 6, rows: 1, [
            Input.text("\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}x"),
        ]),
        // Text-default heart + VS16 takes two columns (FR-TERM-50; replaces ADR 0031 D4's "VS16 does not widen").
        ScreenFixture("vs16-widens-text-default-emoji", columns: 4, rows: 1, [Input.text("\u{2764}\u{FE0F}x")]),
    ]

    static let widths: [ScreenFixture] = [
        ScreenFixture("overwrite-wide-head", columns: 6, rows: 1, [Input.text("中文"), Input.cr, Input.text("a")]),
        ScreenFixture("overwrite-wide-tail", columns: 6, rows: 1, [
            Input.text("中文"), Input.cr, Input.csi("C"), Input.text("b"),
        ]),
        ScreenFixture("wide-over-two-wide-halves", columns: 6, rows: 1, [
            Input.text("中文"), Input.cr, Input.csi("C"), Input.text("字"),
        ]),
        ScreenFixture("wide-at-last-column-wraps", columns: 5, rows: 2, [Input.text("abcd中")]),
        ScreenFixture("wide-on-one-column-screen-dropped", columns: 1, rows: 2, [Input.text("中a")]),
        ScreenFixture("wide-at-last-column-decawm-off-dropped", columns: 5, rows: 2, [
            Input.csi("?7l"), Input.text("abcd中"),
        ]),
    ]

    static let wrapping: [ScreenFixture] = [
        ScreenFixture("full-line-plus-one-wraps-once", columns: 5, rows: 3, [Input.text("abcdef")]),
        ScreenFixture("full-line-sets-pending-wrap", columns: 5, rows: 2, [Input.text("abcde")]),
        ScreenFixture(
            "cr-at-last-column-does-not-wrap",
            columns: 5,
            rows: 2,
            [Input.text("abcde"), Input.cr, Input.text("X")]
        ),
        ScreenFixture("wrap-at-bottom-scrolls", columns: 3, rows: 2, [Input.text("abcdefg")]),
        ScreenFixture(
            "decawm-off-overwrites-last-cell",
            columns: 5,
            rows: 2,
            [Input.csi("?7l"), Input.text("abcdefg")]
        ),
        ScreenFixture("bs-from-pending-wrap", columns: 5, rows: 2, [Input.text("abcde"), Input.bs, Input.text("X")]),
        ScreenFixture(
            "bs-stops-at-column-one",
            columns: 5,
            rows: 1,
            [Input.text("ab"), Input.bs, Input.bs, Input.bs, Input.text("X")]
        ),
    ]

    static let controls: [ScreenFixture] = [
        ScreenFixture("ht-default-stops", columns: 20, rows: 1, [
            Input.text("a"), Input.ht, Input.text("b"), Input.ht, Input.text("c"),
        ]),
        ScreenFixture("ht-at-end-stops-at-last-column", columns: 10, rows: 1, [
            Input.text("a"), Input.ht, Input.ht, Input.ht, Input.text("b"),
        ]),
        ScreenFixture("rep-after-print", columns: 10, rows: 1, [Input.text("ab"), Input.csi("3b")]),
        ScreenFixture("rep-default-count-and-wide", columns: 10, rows: 1, [Input.text("中"), Input.csi("b")]),
        ScreenFixture("rep-after-control-ignored", columns: 10, rows: 1, [Input.text("a"), Input.cr, Input.csi("3b")]),
        ScreenFixture("rep-after-csi-ignored", columns: 10, rows: 1, [
            Input.text("a"), Input.csi("C"), Input.csi("3b"),
        ]),
        ScreenFixture("rep-huge-count-capped", columns: 4, rows: 2, [Input.text("x"), Input.csi("65535b")]),
        ScreenFixture("rep-repeats-base-not-marks", columns: 6, rows: 1, [Input.text("e\u{301}"), Input.csi("2b")]),
    ]

    static let modes: [ScreenFixture] = [
        ScreenFixture("irm-insert", columns: 8, rows: 1, [
            Input.text("abcdefgh"), Input.cr, Input.csi("4h"), Input.text("XY"),
        ]),
        ScreenFixture("irm-insert-cuts-wide-at-edge", columns: 6, rows: 1, [
            Input.text("abc中"), Input.cr, Input.csi("4h"), Input.text("XY"),
        ]),
        ScreenFixture("irm-reset-overwrites", columns: 6, rows: 1, [
            Input.text("abcd"), Input.cr, Input.csi("4h"), Input.text("X"), Input.csi("4l"), Input.text("Y"),
        ]),
        ScreenFixture("lnm-lf-returns-to-column-one", columns: 5, rows: 3, [
            Input.csi("20h"), Input.text("ab"), Input.lf, Input.text("cd"), Input.csi("20l"), Input.lf,
            Input.text("e"),
        ]),
        ScreenFixture("header-hidden-cursor-and-modes", columns: 4, rows: 2, [
            Input.csi("?25l"), Input.csi("4;20h"), Input.text("abcd"),
        ]),
    ]
}
