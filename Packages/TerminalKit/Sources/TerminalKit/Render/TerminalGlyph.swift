import CoreText

/// A glyph ready to draw: the font that has it (a face of the set, a cascade font, or CoreText's fallback), the
/// glyph id and its advance.
struct TerminalGlyph {
    let font: CTFont
    let glyph: CGGlyph
    let advance: CGFloat
}
