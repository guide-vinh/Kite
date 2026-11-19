import CoreGraphics
import CoreText

/// Cell size and line positions of the terminal font, in points, aligned to device pixels at `scale`
/// (ADR 0031 D6): width = advance of "M" rounded to the nearest whole pixel, as SwiftTerm's view snaps it
/// (`KiteTerminalView.snappedCellWidth`), so both engines fit the same columns in the same width (TE-MIG-03: rounded
/// up, 8.04 pt at 13 pt became 8.5 pt at 2×, 6 % fewer columns); height = ascent + descent + leading, rounded up.
struct TerminalCellMetrics: Sendable, Equatable {
    let scale: CGFloat
    let cellWidth: CGFloat
    let cellHeight: CGFloat
    /// Distance from the cell top to the baseline.
    let baseline: CGFloat
    /// Distance from the cell top to the top of the underline.
    let underlineTop: CGFloat
    /// Distance from the cell top to the top of the strikethrough.
    let strikethroughTop: CGFloat
    /// Thickness of underline, strikethrough and overline.
    let lineThickness: CGFloat

    init(font: CTFont, scale: CGFloat) {
        self.scale = scale
        let ascent = CTFontGetAscent(font)
        let descent = CTFontGetDescent(font)
        let leading = CTFontGetLeading(font)
        cellWidth = max(Self.roundToPixel(Self.referenceAdvance(font), scale: scale), Self.minimumLine(scale))
        cellHeight = Self.ceilToPixel(ascent + descent + leading, scale: scale)
        let line = max(Self.roundToPixel(CTFontGetUnderlineThickness(font), scale: scale), Self.minimumLine(scale))
        lineThickness = line
        let base = Self.roundToPixel(leading / 2 + ascent, scale: scale)
        baseline = base
        // CTFontGetUnderlinePosition is negative below the baseline and gives the line's centre.
        let underlineCentre = base - CTFontGetUnderlinePosition(font)
        underlineTop = min(Self.roundToPixel(underlineCentre - line / 2, scale: scale), cellHeight - line)
        let strikeCentre = base - CTFontGetXHeight(font) * TerminalRenderLayout.strikethroughXHeightFraction
        strikethroughTop = Self.roundToPixel(strikeCentre - line / 2, scale: scale)
    }

    /// The thinnest line, one device pixel at `scale`, in points.
    static func minimumLine(_ scale: CGFloat) -> CGFloat {
        TerminalRenderLayout.minimumLineDevicePixels / scale
    }

    static func roundToPixel(_ value: CGFloat, scale: CGFloat) -> CGFloat {
        (value * scale).rounded() / scale
    }

    static func ceilToPixel(_ value: CGFloat, scale: CGFloat) -> CGFloat {
        max((value * scale).rounded(.up), TerminalRenderLayout.minimumLineDevicePixels) / scale
    }

    private static func referenceAdvance(_ font: CTFont) -> CGFloat {
        var units = Array(String(TerminalRenderLayout.cellWidthReference).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        guard CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count) else {
            // A font without "M" still has a size; its em-based monospace width is the closest stand-in.
            return CTFontGetSize(font) * TerminalRenderLayout.missingReferenceWidthFraction
        }
        return CGFloat(CTFontGetAdvancesForGlyphs(font, .horizontal, &glyphs, nil, glyphs.count))
    }
}
