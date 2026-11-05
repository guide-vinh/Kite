import CoreGraphics

/// Sizes of the Find in Files popup (the centred card with the query, the grouped results and the preview).
extension Layout {
    /// The card's width as a fraction of the window's content width (JetBrains' Find in Files is about this wide).
    static let findPopupWidthFraction: CGFloat = 0.6
    /// The card's height as a fraction of the window's content height.
    static let findPopupHeightFraction: CGFloat = 0.7
    /// The card is never narrower than this (unless the window is): room for the field, its three toggles and the two
    /// glob fields side by side.
    static let findPopupMinWidth: CGFloat = 560
    /// The card is never lower than this (unless the window is): the query rows, a few result lines and the preview.
    static let findPopupMinHeight: CGFloat = 372
    /// Space kept between the card and each window edge when the window is too small for the minimum size.
    static let findPopupWindowMargin: CGFloat = 16
    /// Height of the filter line under the query row (the globs and the match summary).
    static let findPopupTitleRowHeight: CGFloat = 36
    /// The preview's share of the card's height; the results list takes the rest.
    static let findPopupPreviewFraction: CGFloat = 0.4
    /// Height of the preview's header row (file icon, path and line).
    static let findPopupPreviewHeaderHeight: CGFloat = 28
    /// Space between the preview's gutter (line numbers) and its code.
    static let findPopupPreviewGutterSpacing: CGFloat = 12
    /// Space kept at least above and below the preview's lines; the room a whole line does not fill is split between
    /// the two.
    static let findPopupPreviewVerticalPadding: CGFloat = 6
    /// The results list fades out over this much at its top and bottom edges, so a row it cuts never shows as a stray
    /// line; the list keeps the same margin around its content, so the scrolled-to selection stays clear of the fades.
    static let findPopupResultsFadeHeight: CGFloat = 8
    /// Height of the popup's text fields (the query and the two globs).
    static let findPopupFieldHeight: CGFloat = 28
    /// Space between a popup field's border and its text.
    static let findPopupFieldHorizontalPadding: CGFloat = 8
    /// Corner radius of the popup's text fields.
    static let findPopupFieldCornerRadius: CGFloat = 6
    /// Width of the accent bar at the left edge of the preview's match line.
    static let findPopupMatchBarWidth: CGFloat = 2
}
