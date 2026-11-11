import CoreGraphics

/// Ranges, proportions and line weights of box drawing and block elements (TE-REN-03; CLAUDE.md §4).
enum TerminalBoxLayout {
    /// Box Drawing block, U+2500–U+257F.
    static let lineScalars: ClosedRange<UInt32> = 0x2500 ... 0x257F
    /// Block Elements block, U+2580–U+259F.
    static let blockScalars: ClosedRange<UInt32> = 0x2580 ... 0x259F
    /// The technical line symbols `⎸ ⎹ ⎺ ⎻ ⎼ ⎽ ⎾ ⎿`, U+23B8–U+23BF (Claude Code marks tool results with `⎿`).
    static let technicalScalars: ClosedRange<UInt32> = 0x23B8 ... 0x23BF
    /// Where the scan lines `⎺ ⎻ ⎼ ⎽` (scan lines 1, 3, 7 and 9 of nine) lie, in eighths of the cell from its top.
    static let scanLineEighths = [0, 2, 6, 8]
    /// Arms per line character (up, right, down, left).
    static let armCount = 4
    /// Block elements are measured in eighths of the cell.
    static let eighths = 8
    /// Thinnest light line in points (1 device pixel at 1×, 2 at 2×), so box lines read like the font's own strokes
    /// even when its underline is thinner. Heavy and double lines scale from the light width.
    static let minimumLightLinePoints: CGFloat = 1
    /// A heavy line is this many light lines thick.
    static let heavyLightMultiple = 2
    /// A double line spans this many light lines (line, gap, line).
    static let doubleLightMultiple = 3
    /// The gap between dashes of a dashed line, as a fraction of one dash period (at least one device pixel).
    static let dashGapFraction: CGFloat = 0.4
    /// Opacity of the foreground in `░`, `▒` and `▓`.
    static let lightShadeOpacity = 0.25
    static let mediumShadeOpacity = 0.5
    static let darkShadeOpacity = 0.75
}
