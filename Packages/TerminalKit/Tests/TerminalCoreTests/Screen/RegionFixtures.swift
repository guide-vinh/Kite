/// Scroll region and origin mode fixtures (brief T4 round B items 1–2): DECSTBM, IND/NEL/RI/LF at the margins,
/// IL/DL inside and outside the region, SU/SD with a region, invalid DECSTBM, DECOM addressing. Most start from a
/// 5 × 6 screen with rows `1` to `6`. Every byte stream is written by us from ECMA-48, the VT510 manual and xterm
/// `ctlseqs`.
enum RegionFixtures {
    private typealias Input = ScreenInput

    static let all: [ScreenFixture] = scrolling + editing + margins + origin

    static let scrolling: [ScreenFixture] = [
        numbered("decstbm-lf-at-region-bottom-scrolls-region", "2;4r", "4;1H", Input.lf, Input.text("x")),
        numbered("ri-at-region-top-scrolls-down", "2;4r", "2;1H", Input.esc("M"), Input.text("x")),
        numbered(
            "ind-nel-at-region-bottom", "2;4r", "4;3H",
            Input.esc("D"), Input.text("x"), Input.esc("E"), Input.text("y")
        ),
        numbered("lf-below-region-stops-at-last-row", "2;3r", "6;1H", Input.lf, Input.lf, Input.text("x")),
        numbered("ri-above-region-stops-at-first-row", "3;5r", "1;1H", Input.esc("M"), Input.text("x")),
        numbered("su-with-region", "2;4r", "1;1H", Input.csi("2S")),
        numbered("sd-with-region", "2;4r", "1;1H", Input.csi("T")),
    ]

    static let editing: [ScreenFixture] = [
        numbered("il-inside-region", "2;5r", "3;2H", Input.csi("L")),
        numbered("dl-inside-region", "2;5r", "3;2H", Input.csi("2M")),
        numbered("il-below-region-does-nothing", "2;4r", "6;2H", Input.csi("L")),
        numbered("dl-above-region-does-nothing", "2;4r", "1;2H", Input.csi("M")),
        numbered(
            "cuu-cud-stop-at-margins",
            "2;4r",
            "3;1H",
            Input.csi("9A"),
            Input.text("u"),
            Input.csi("9B"),
            Input.text("d")
        ),
    ]

    static let margins: [ScreenFixture] = [
        numbered("decstbm-invalid-ignored", "5;3H", "3;3r", Input.csi("4;2r"), Input.text("x")),
        numbered("decstbm-bottom-clamped", "3;99r", "3;3H"),
        numbered("decstbm-missing-resets-full", "2;4r", "3;3H", Input.csi("r")),
        numbered("decstbm-homes-cursor", "5;5H", "2;4r", Input.text("x")),
    ]

    static let origin: [ScreenFixture] = [
        numbered(
            "decom-cup-relative-and-clamped", "3;5r", "?6h",
            Input.csi("1;1H"), Input.text("a"), Input.csi("2;3H"), Input.text("b"), Input.csi("99;2H"), Input.text("c")
        ),
        numbered(
            "decom-vpa-vpr-clamped", "2;4r", "?6h",
            Input.csi("2d"), Input.text("v"), Input.csi("9e"), Input.text("w")
        ),
        numbered("decom-set-homes-to-region-top", "2;4r", "5;5H", Input.csi("?6h"), Input.text("x")),
        numbered("decom-reset-homes-absolute", "2;4r", "?6h", Input.csi("3;3H"), Input.csi("?6l"), Input.text("x")),
        numbered("decstbm-with-decom-homes-to-region-top", "?6h", "3;5r", Input.text("x")),
    ]

    /// A 5 × 6 screen with rows `1` to `6`, then `CSI first`, `CSI second` and the rest.
    private static func numbered(_ name: String, _ first: String, _ second: String, _ rest: [UInt8]...)
        -> ScreenFixture
    {
        ScreenFixture(name, columns: 5, rows: 6, [Input.numberedRows(6), Input.csi(first), Input.csi(second)] + rest)
    }
}
