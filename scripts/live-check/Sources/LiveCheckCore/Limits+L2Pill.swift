import Foundation

/// L2.ai.codexPill: the terminal pill's leading mark, mirrored from the app (`App/Constants/Layout+Chips.swift`), and
/// the thresholds of the glyph comparison (`L2PillGlyph`).
public extension Limits {
    /// `Layout.terminalPillHeight` (24 pt at the default UI text size): the pill's AX height over it is the scale.
    static let pillHeight = 24.0
    /// `Layout.terminalPillHorizontalPadding`: the mark starts this far inside the pill's leading edge.
    static let pillHorizontalPadding = 10.0
    /// The width of the box cropped for the mark: the 11 pt glyph (`Layout.terminalPillClaudeGlyphSize`) plus room
    /// for a wider one, ending before the title (padding 10 + glyph 11 + `Layout.terminalPillInnerGap` 6 = 27 pt).
    static let pillMarkBoxWidth = 16.0
    /// Points left out above and below the mark box, so the pill's outline (`TerminalPillRestEdge`) is not in it.
    static let pillMarkVerticalInset = 4.0
    /// A pixel is ink when one colour channel differs from the box's most common colour by more than this.
    static let pillInkChannelDelta = 40
    /// Fewer ink pixels than this: no glyph is drawn in the box (or the screenshot is blank).
    static let pillMinimumInkPixels = 12
    /// The two marks are the same glyph when their ink masks overlap at least this much (intersection over union).
    static let pillSameGlyphOverlap = 0.7
    /// The masks are compared at every offset up to this many pixels each way (rounding of the pills' positions).
    static let pillGlyphShift = 1
}
