/// Erase / insert / delete fixtures: ED 0/1/2/3, EL 0/1/2, ECH, ICH, DCH (each also cutting a wide pair), IL, DL,
/// SU, SD (brief T4 round A). Rows are filled with `ab中cd` (中 in columns 3–4) or with row numbers.
enum EditFixtures {
    private typealias Input = ScreenInput

    static let all: [ScreenFixture] = erase + characters + lines

    static let erase: [ScreenFixture] = [
        wideRows("ed-0-from-wide-tail", "2;4H", "J"),
        wideRows("ed-0-default-zero", "2;2H", "0J"),
        wideRows("ed-1-to-wide-head", "2;3H", "1J"),
        wideRows("ed-2-all-cursor-stays", "2;3H", "2J"),
        wideRows("ed-3-no-op-until-scrollback", "2;3H", "3J"),
        wideRows("decsed-treated-as-ed", "2;4H", "?J"),
        wideRows("el-0-from-wide-tail", "2;4H", "K"),
        wideRows("el-1-to-wide-head", "2;3H", "1K"),
        wideRows("el-2-whole-line", "2;3H", "2K"),
        wideRows("decsel-treated-as-el", "2;3H", "?1K"),
        wideRows("ech-cuts-wide-pair", "1;2H", "2X"),
        wideRows("ech-huge-count-clamped", "1;4H", "65535X"),
        ScreenFixture("el-0-clears-soft-wrap-mark", columns: 3, rows: 2, [
            Input.text("abcd"), Input.csi("1;2H"), Input.csi("K"),
        ]),
    ]

    static let characters: [ScreenFixture] = [
        wideRows("ich-at-wide-tail-blanks-pair", "1;4H", "@"),
        wideRows("ich-pushes-wide-past-edge", "1;2H", "3@"),
        wideRows("ich-huge-count-clamped", "1;2H", "65535@"),
        wideRows("dch-at-wide-tail-blanks-pair", "1;4H", "P"),
        wideRows("dch-deleting-wide-head-blanks-tail", "1;2H", "2P"),
        wideRows("dch-huge-count-clamped", "1;2H", "65535P"),
    ]

    static let lines: [ScreenFixture] = [
        numberedRows("il-inserts-at-cursor-row", "2;3H", "L"),
        numberedRows("il-huge-count-clamped", "2;3H", "65535L"),
        numberedRows("dl-deletes-at-cursor-row", "2;3H", "2M"),
        numberedRows("dl-huge-count-clamped", "2;3H", "65535M"),
        numberedRows("su-scrolls-up", "2;3H", "S"),
        numberedRows("su-huge-count-clamped", "2;3H", "65535S"),
        numberedRows("sd-scrolls-down", "2;3H", "2T"),
        numberedRows("sd-huge-count-clamped", "2;3H", "65535T"),
    ]

    /// 6 × 3 rows of `ab中cd`, then `position` (CUP) and `edit` (a CSI body).
    private static func wideRows(_ name: String, _ position: String, _ edit: String) -> ScreenFixture {
        let row = Input.text("ab中cd")
        return ScreenFixture(name, columns: 6, rows: 3, [
            row, Input.crlf, row, Input.crlf, row, Input.csi(position), Input.csi(edit),
        ])
    }

    /// 5 × 4 rows `1` to `4`, then `position` (CUP) and `edit` (a CSI body).
    private static func numberedRows(_ name: String, _ position: String, _ edit: String) -> ScreenFixture {
        ScreenFixture(name, columns: 5, rows: 4, [
            Input.text("1a"), Input.crlf, Input.text("2b"), Input.crlf, Input.text("3c"), Input.crlf,
            Input.text("4d"), Input.csi(position), Input.csi(edit),
        ])
    }
}
