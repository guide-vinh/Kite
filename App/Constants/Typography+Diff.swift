import SwiftUI

/// Type of the diff tab (`docs/design/git/spec.md` §7).
extension Typography {
    /// The tab chip's glyph (14).
    static let diffTabGlyph = FontToken.glyph(14)
    /// The tab chip's "diff" tag (10 semibold).
    static let diffTabTag = FontToken(size: 10, weight: .semibold)
    /// Stats in the header (11 semibold).
    static let diffStats = FontToken(size: TypeRamp.secondary, weight: .semibold)
    /// A note pill (10.5 semibold).
    static let diffNote = FontToken(size: TypeRamp.caption, weight: .semibold)
    /// The toggle's items and the chip (11.5 medium).
    static let diffControl = FontToken(size: TypeRamp.hint, weight: .medium)
    /// The chip's glyph.
    static let diffChipGlyph = FontToken.glyph(Layout.diffRenameArrowSize, weight: .semibold)
    /// The rename arrow (10).
    static let diffRenameArrow = FontToken.glyph(Layout.diffRenameArrowSize, weight: .medium)
}
