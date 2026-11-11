import AppKit
import CoreText

/// The cascade entry that draws `⎾ ⎿` (`TerminalKitDefaults.cellFittedScalars`) at cell height in the SwiftTerm
/// engine (TE-REN-02). Kite's own renderer paints them as paths instead (`TerminalBoxDrawingTable`, TE-REN-03).
///
/// No macOS font draws `⎿` across a narrow cell: Apple Symbols' stops at the cap height (0…7.0 pt at 13 pt, while
/// the cell top is 13 pt above the baseline); Hiragino's (CoreText's own fallback) is full height but made for a
/// double-width cell, its stem at 5.8 pt of an 8 pt cell. The entry is `TerminalKitDefaults.cellFittedFontName`
/// restricted to those scalars (`characterSet`, so it draws nothing else) with a scale matrix that lifts the glyphs'
/// top to the top of SwiftTerm's cell and keeps their right edge inside the cell. CoreText keeps a cascade
/// descriptor's scale but drops its translation (measured on macOS 27), so the glyphs are scaled about their origin
/// on the baseline.
enum TerminalCellFittedFallback {
    /// The descriptor of `name` at `base`'s size, drawing only `scalars`, scaled to `base`'s SwiftTerm cell; unscaled
    /// when the font has none of `scalars`.
    static func descriptor(name: String, scalars: String, base: NSFont) -> NSFontDescriptor {
        let restricted = NSFontDescriptor(name: name, size: base.pointSize)
            .addingAttributes([.characterSet: CharacterSet(charactersIn: scalars)])
        guard let font = NSFont(name: name, size: base.pointSize) else {
            return restricted
        }
        let inks = scalars.unicodeScalars.compactMap { inkBounds(of: $0, in: font as CTFont) }
        guard let top = inks.map(\.maxY).max(), let right = inks.map(\.maxX).max(), top > 0, right > 0 else {
            return restricted
        }
        let vertical = cellTop(of: base) / top
        let horizontal = min(vertical, cellWidth(of: base) / right)
        let scale = AffineTransform(m11: horizontal, m12: 0, m21: 0, m22: vertical, tX: 0, tY: 0)
        return restricted.addingAttributes([.matrix: scale])
    }

    /// How far the top of SwiftTerm's cell lies above the baseline, in points: the cell is
    /// `ceil(ascent + descent + leading)` high and the baseline `ceil(descent + leading)` above its bottom
    /// (SwiftTerm `computeFontDimensions`, `drawTerminalContents`).
    static func cellTop(of font: NSFont) -> CGFloat {
        let ascent = CTFontGetAscent(font), descent = CTFontGetDescent(font), leading = CTFontGetLeading(font)
        return (ascent + descent + leading).rounded(.up) - (descent + leading).rounded(.up)
    }

    /// SwiftTerm's cell width: the advance of `TerminalKitDefaults.cellWidthGlyphName`.
    static func cellWidth(of font: NSFont) -> CGFloat {
        font.advancement(forGlyph: font.glyph(withName: TerminalKitDefaults.cellWidthGlyphName)).width
    }

    /// The ink box of `scalar` in `font` (points from the glyph origin), nil when the font lacks it.
    static func inkBounds(of scalar: Unicode.Scalar, in font: CTFont) -> CGRect? {
        let units = Array(String(scalar).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        guard CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count), glyphs[0] != 0 else {
            return nil
        }
        var bounds = CGRect.zero
        CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyphs, &bounds, 1)
        return bounds
    }
}
