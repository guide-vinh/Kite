import AppKit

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
    /// The macOS text styles Kite's text-style fonts use (`FontToken.style`: `Typography.body`, `.callout`,
    /// `.caption`, `.headline`). At Medium SwiftUI draws them with the style's own, taller line height (callout: 12 pt
    /// in a 17 pt line, where a 12 pt system font's line is 15), so a frame is also matched against each of them, and
    /// before the generic sizes (RV1-P4 pattern 4: 99 labels read one size too large).
    static let inferredTextStyles: [NSFont.TextStyle] = [.caption1, .callout, .body, .headline]

    // MARK: Overlap

    /// Two frames overlap only when their intersection is wider and taller than this (points): touching frames and
    /// anti-aliased edges share a fraction of a point.
    static let overlapTolerance = 1.0
    /// An interactive element wholly inside a sibling interactive element at least this many times its area is a
    /// control nested in the other (a tab pill's close button), not an overlap (RV1-P4 pattern 1, Lead rule).
    /// Partial overlaps and stacks of similar size still count.
    static let nestedControlAreaRatio = 4.0

    // MARK: Scrolling

    /// An element under a scrolling ancestor is on screen only when at least this much of it (points, in both
    /// directions) lies inside what its scroll views show; otherwise no check judges it (a row scrolled away, or a
    /// lazy row SwiftUI keeps unplaced; RV1-P4 pattern 2).
    static let minimumVisibleExtent = 1.0

    // MARK: Outside

    /// An element may stick out of the window's content or its parent by this much (points): focus rings and
    /// SwiftUI's rounding reach a point beyond a frame.
    static let outsideTolerance = 1.0
    /// How far an AppKit text field reaches past the frame SwiftUI gives it (points), on top of `outsideTolerance`:
    /// `NSTextField` reports alignment-rect insets of 2 pt left and right, and SwiftUI places the alignment rect, so
    /// the field's frame is 2 pt wider on each side than its `NSViewRepresentable` slot (measured on
    /// `FocusOnAppearTextField`, `FindPopupNativeField`, `AppKitTextField`; RV1-P4 pattern 3). Text fields only.
    static let textFieldOutsetAllowance = 2.0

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
    /// A colour that fills at least this share of one pixel row of a text's frame is a band in that row: a
    /// highlight, a selected row's fill, a code block's background, a step of a gradient (`ColorHistogram`). Glyph ink
    /// never fills half a row.
    static let contrastBandRowShare = 0.5
    /// A colour most of whose pixels (this share) lie in rows it fills as a band is a band, never the text's colour:
    /// it is the background when it is the frame's most common colour (the text's own background), otherwise it is
    /// neither (RV1-P4 pattern 5: the Find preview's match band, a tree row's gradient).
    static let contrastBandPixelShare = 0.5
    /// Bits per channel of the colour bins (`ColorHistogram`): 5 bits put shades within 8/255 in one bin.
    static let contrastColorBinBits = 5
    /// Pixels less opaque than this are skipped when sampling (nothing opaque was drawn there).
    static let contrastMinimumAlpha = 0.5
    /// A text is covered, and its contrast not judged, when something drawn above the view that draws it (a popup
    /// card, its scrim, a menu) changed at least this share of the pixels that view draws in the text's frame
    /// (`CoveredTextProbe`; RV1-P4 pattern 5).
    static let coveredTextMinimumShare = 0.5
    /// How far (0...1 per channel, about 8 of 255) a window pixel may differ from the text's view drawn alone before
    /// it counts as changed by something above: drawing the view alone and in its window differ by rounding only, and
    /// Kite's scrim darkens a dark panel by about 12 of 255 (`button-open-kiteSky-extraLarge-dark`: #1A212B → #0E141B).
    static let coveredColorTolerance = 0.03
}
