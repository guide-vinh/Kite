import CoreGraphics
import CoreText
import TerminalCore

/// Glyphs of one font and colour collected along a row and drawn with one `CTFontDrawGlyphs` call.
struct TerminalGlyphBatch {
    private var font: CTFont?
    private var color: TerminalRGB?
    private var glyphs: [CGGlyph] = []
    private var positions: [CGPoint] = []

    /// Adds `glyph` at `position` (baseline origin), drawing the batch first when font or colour differ.
    mutating func add(
        _ glyph: TerminalGlyph, at position: CGPoint, color: TerminalRGB, in context: CGContext,
        colors: TerminalColorCache
    ) {
        // Identity, not `==`: `==` on two CTFonts compares their descriptors (dictionaries). The glyph cache hands out
        // one font object per face or fallback, so the same font is almost always the same object.
        if let font, font !== glyph.font || self.color != color {
            flush(in: context, colors: colors)
        }
        font = glyph.font
        self.color = color
        glyphs.append(glyph.glyph)
        positions.append(position)
    }

    /// Draws and empties the batch.
    mutating func flush(in context: CGContext, colors: TerminalColorCache) {
        defer {
            glyphs.removeAll(keepingCapacity: true)
            positions.removeAll(keepingCapacity: true)
            font = nil
            color = nil
        }
        guard let font, let color, !glyphs.isEmpty else {
            return
        }
        context.setFillColor(colors.color(color))
        CTFontDrawGlyphs(font, glyphs, positions, glyphs.count, context)
    }
}
