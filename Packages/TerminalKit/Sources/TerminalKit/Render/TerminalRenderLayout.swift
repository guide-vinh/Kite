import CoreGraphics

/// Sizes and fractions of the own terminal renderer (CLAUDE.md §4: no inline numbers; ADR 0031 D6).
enum TerminalRenderLayout {
    /// Backing scale used while the view has no window (offscreen, before it is added to one).
    static let defaultBackingScale: CGFloat = 1
    /// The character whose advance is the cell width.
    static let cellWidthReference: Unicode.Scalar = "M"
    /// Cell width as a fraction of the point size when the font has no "M" (typical monospace advance).
    static let missingReferenceWidthFraction: CGFloat = 0.6
    /// Smallest grid the view reports, so a tiny frame never yields a zero-sized screen.
    static let minimumColumns = 1
    static let minimumRows = 1
    /// Dim (SGR 2) [design choice]: the foreground moves this fraction of the way toward the background.
    static let dimForegroundFraction: CGFloat = 0.4
    /// Horizontal skew (tan of the slant) of a synthesised italic when the font has no italic face.
    static let syntheticItalicSkew: CGFloat = 0.2
    /// Thinnest drawn line, in device pixels (underline, strike, overline, cursor outline).
    static let minimumLineDevicePixels: CGFloat = 1
    /// The strikethrough sits at this fraction of the x-height above the baseline.
    static let strikethroughXHeightFraction: CGFloat = 0.5
    /// Bar cursor width as a fraction of the cell width (at least `minimumLineDevicePixels`).
    static let barCursorWidthFraction: CGFloat = 0.12
    /// Underline cursor height as a fraction of the cell height (at least `minimumLineDevicePixels`).
    static let underlineCursorHeightFraction: CGFloat = 0.1
    /// Ligatures off (kCTLigatureAttributeName value 0: only ligatures required for correct rendering).
    static let ligaturesOff = 0
    /// A wide character spans this many cells.
    static let wideCellSpan = 2
    /// A double underline is this many lines of the line thickness…
    static let doubleUnderlineLines: CGFloat = 2
    /// …with this gap between them, in line thicknesses.
    static let doubleUnderlineGapLines: CGFloat = 1
    /// Peak height of a curly underline above and below its centre, in line thicknesses.
    static let curlyUnderlineAmplitudeLines: CGFloat = 1.5
    /// A dotted underline repeats every this many line thicknesses (one dot, then a gap).
    static let dottedUnderlinePeriodLines: CGFloat = 2
    /// The gap between dashes of a dashed underline, as a fraction of the cell width (at least one device pixel).
    static let dashedUnderlineGapFraction: CGFloat = 0.3
    /// Rows above and below a dirty row that are redrawn with it (overflowing diacritics, ADR 0031 D6).
    static let neighbourRows = 1
    /// Columns left and right of a clip rect whose cells are drawn with it (brief KX-06): a cell further away cannot
    /// paint inside the clip (glyphs overflow their cell by less, a wide cell is drawn with its head). Twice the
    /// cursor overlay's margin, which makes the same assumption with one column.
    static let clipMarginColumns = 2
    /// Columns left and right of the cursor's cells that the blinking cursor's overlay also covers (glyphs that
    /// overflow their cell, brief T17 round B4).
    static let cursorOverlayMarginColumns = 1
    /// Pixel layout of the view's backing store when the context it is copied into does not say (32-bit BGRA,
    /// premultiplied alpha: the usual layer backing layout).
    static let backingBitmapInfo: UInt32 =
        CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
}
