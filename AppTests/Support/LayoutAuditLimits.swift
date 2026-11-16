import Foundation

/// Every threshold and tolerance of the layout audit (`LayoutAudit`, `LayoutChecks`). A finding is held against
/// these numbers only; changing one is a reviewed decision, never a silent relaxation (brief RV1 item 1).
enum LayoutAuditLimits {
    // MARK: Collection

    /// The most elements collected from one window; a real Kite window has a few hundred. Beyond it the walk stops
    /// and the audit records a finding-free issue (`LayoutAudit`), so a runaway tree cannot hang a suite.
    static let maximumElements = 5000
    /// The deepest nesting walked (views and accessibility elements together).
    static let maximumDepth = 64
    /// The longest time one audit may take on a real Kite screen (the hosted Settings test asserts it).
    static let maximumAuditTime: Duration = .seconds(2)

    // MARK: Truncation

    /// Text may need this much more width or height than its frame before it counts as truncated (points): glyph
    /// measurement and SwiftUI's pixel rounding differ by a fraction of a point.
    static let textFitTolerance = 1.0
    /// The smallest and largest system font sizes a SwiftUI text's frame height is matched against (points).
    static let inferredFontSizes = stride(from: 8.0, through: 40.0, by: 0.5)
    /// A frame height matches `lines` lines of a font when it differs from their height by at most this per line
    /// (points): SwiftUI's line heights differ from `NSLayoutManager.defaultLineHeight` by up to a point (Settings
    /// footnotes: two lines in 28 pt, where the default line height of 11 pt is 13 and of 12 pt is 15).
    static let lineHeightTolerance = 1.0
    /// The most lines a frame is tried as when its text may wrap.
    static let maximumInferredLines = 12

    // MARK: Overlap

    /// Two frames overlap only when their intersection is wider and taller than this (points): touching frames and
    /// anti-aliased edges share a fraction of a point.
    static let overlapTolerance = 1.0

    // MARK: Outside

    /// An element may stick out of the window's content or its parent by this much (points): focus rings and
    /// SwiftUI's rounding reach a point beyond a frame.
    static let outsideTolerance = 1.0

    // MARK: Contrast

    /// WCAG AA for normal text.
    static let contrastMinimum = WCAGContrast.text
    /// WCAG AA for large text (≥ `largeTextSize`, or ≥ `largeBoldTextSize` bold).
    static let largeTextContrastMinimum = WCAGContrast.nonText
    /// WCAG's large text: 18 pt regular (points).
    static let largeTextSize = 18.0
    /// WCAG's large text: 14 pt bold (points).
    static let largeBoldTextSize = 14.0
    /// The `NSFont.Weight` raw value from which text counts as bold (`.bold` and heavier; semibold does not count).
    static let boldWeight = 0.4
    /// The least share of a text frame's pixels a colour must cover to count as the text colour: anti-aliased edges
    /// make many one-off shades; a glyph's core covers more than this even for short labels.
    static let contrastMinimumTextShare = 0.02
    /// Bits per channel of the colour bins (`ColorHistogram`): 5 bits put shades within 8/255 in one bin.
    static let contrastColorBinBits = 5
    /// Pixels less opaque than this are skipped when sampling (nothing opaque was drawn there).
    static let contrastMinimumAlpha = 0.5
}
