/// Cursor-movement fixtures (CUU CUD CUF CUB CNL CPL CHA HPA HPR VPA VPR CUP HVP): a normal move printing `X`, then
/// a huge count (65535) clamped at the edge printing `Y`, and the 0/missing = 1 defaults (TE-SCR-13). 10 × 5 grid.
enum CursorFixtures {
    private typealias Input = ScreenInput
    private static let columns = 10
    private static let rows = 5

    static let all: [ScreenFixture] = [
        fixture("cuu-up-and-clamp-at-top", "3;5H", "2A", "65535A", "0A"),
        fixture("cud-down-and-clamp-at-bottom", "2;5H", "2B", "65535B", "0B"),
        fixture("cuf-right-and-clamp-at-right", "2;2H", "3C", "65535C", "0C"),
        fixture("cub-left-and-clamp-at-left", "2;9H", "3D", "65535D", "0D"),
        fixture("cnl-next-line-and-clamp", "2;5H", "E", "65535E", "0E"),
        fixture("cpl-previous-line-and-clamp", "4;5H", "F", "65535F", "0F"),
        fixture("cha-column-and-clamp", "2;5H", "3G", "65535G", "0G"),
        fixture("hpa-column-and-clamp", "2;5H", "3`", "65535`", "`"),
        fixture("hpr-right-and-clamp", "2;2H", "2a", "65535a", "0a"),
        fixture("vpa-row-and-clamp", "1;3H", "4d", "65535d", "0d"),
        fixture("vpr-down-and-clamp", "1;3H", "2e", "65535e", "e"),
        fixture("cup-position-and-clamp", "1;1H", "3;4H", "65535;65535H", "0;0H"),
        fixture("hvp-position-and-clamp", "1;1H", "3;4f", "65535;65535f", "f"),
        ScreenFixture("cup-column-only-and-row-only", columns: columns, rows: rows, [
            Input.csi(";5H"), Input.text("X"), Input.csi("3H"), Input.text("Y"),
        ]),
        ScreenFixture("cursor-move-clears-pending-wrap", columns: columns, rows: rows, [
            Input.text("abcdefghij"), Input.csi("D"), Input.csi("C"), Input.text("Z"),
        ]),
    ]

    /// `start` positions the cursor, `move` then prints `X`, `huge` then prints `Y`, `zero` then prints `Z`.
    private static func fixture(_ name: String, _ start: String, _ move: String, _ huge: String, _ zero: String)
        -> ScreenFixture
    {
        ScreenFixture(name, columns: columns, rows: rows, [
            Input.csi(start), Input.text("@"), Input.csi(start),
            Input.csi(move), Input.text("X"), Input.csi(huge), Input.text("Y"), Input.csi(zero), Input.text("Z"),
        ])
    }
}
