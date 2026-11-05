import SwiftUI

/// Floating Glass type for the shared controls (`docs/design/floating-glass/spec.md` §6, §9).
extension Typography {
    /// An icon button's glyph (15; a caller may set a smaller one on its label, e.g. the terminal's 14 pt "+").
    static let iconButtonGlyph = Font.system(size: iconButtonGlyphSize)
    /// Point size of an icon button's glyph.
    static let iconButtonGlyphSize: CGFloat = 15
}
