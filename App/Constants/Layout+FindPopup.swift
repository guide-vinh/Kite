import CoreGraphics

/// Sizes of the Find in Files popup (the centred card with the query, the grouped results and the preview).
extension Layout {
    /// The card's width (round 3, Fable): 840 pt, or less when the window leaves under `findPopupWindowMargin` on a
    /// side.
    static let findPopupWidth: ScalableLength = 840
    /// Space kept between the card and the window's left and right edges.
    static let findPopupWindowMargin: CGFloat = 80
    /// The card's height as a fraction of the window's content height.
    static let findPopupHeightFraction: CGFloat = 0.7
    /// The card is never lower than this (unless the window is): the query rows, a few result lines and the preview.
    static let findPopupMinHeight: ScalableLength = 372
    /// Space kept between the card and the window's top and bottom edges when the window is too low for the minimum
    /// height.
    static let findPopupVerticalWindowMargin: CGFloat = 16
    /// Height of the filter line under the query row (the globs and the match summary).
    static let findPopupTitleRowHeight: ScalableLength = 36
    /// The preview's share of the card's height; the results list takes the rest.
    static let findPopupPreviewFraction: CGFloat = 0.4
    /// Height of the preview's header row (file icon, path and line).
    static let findPopupPreviewHeaderHeight: ScalableLength = 28
    /// Space between the preview's gutter (line numbers) and its code.
    static let findPopupPreviewGutterSpacing: CGFloat = 12
    /// Space kept at least above and below the preview's lines; the room a whole line does not fill is split between
    /// the two.
    static let findPopupPreviewVerticalPadding: CGFloat = 6
    /// The results list fades out over this much at its top and bottom edges, so a row it cuts never shows as a stray
    /// line; the list keeps the same margin around its content, so the scrolled-to selection stays clear of the fades.
    static let findPopupResultsFadeHeight: ScalableLength = 8
    /// Height of the popup's text fields (the query and the two globs).
    static let findPopupFieldHeight: ScalableLength = 28
    /// The text line of the popup's query field (17 pt at Medium).
    static let findPopupQueryTextHeight = FindPopupFieldTextHeight(small: 19, medium: 20, large: 24, extraLarge: 26)
    /// The text line of the popup's glob fields (13 pt at Medium).
    static let findPopupGlobTextHeight = FindPopupFieldTextHeight(small: 15, medium: 16, large: 19, extraLarge: 20)
    /// Space between a popup field's border and its text.
    static let findPopupFieldHorizontalPadding: ScalableLength = 8
    /// Narrowest a glob field may be and still show `*Tests.swift` whole; narrower, the disclosure drops its label.
    static let findPopupGlobMinWidth: ScalableLength = 96
    /// The width kept for the filter line's leading glyph when working out what fits that row.
    static let findPopupFilterGlyphWidth: ScalableLength = 16
    /// Corner radius of the popup's text fields.
    static let findPopupFieldCornerRadius: CGFloat = 6
    /// Width of the accent bar at the left edge of the preview's match line.
    static let findPopupMatchBarWidth: CGFloat = 2
}
