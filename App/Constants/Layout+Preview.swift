import CoreGraphics

/// Sizes of the Markdown preview and the image preview (step 44 items 7 and 8).
extension Layout {
    /// The narrowest the editor and the preview each get side by side. Below twice this (scaled), the preview
    /// replaces the editor until the main area is wide enough again (`MarkdownPreviewLayout`).
    static let markdownPreviewMinPaneWidth: ScalableLength = 280
    /// Padding around the preview's content.
    static let markdownPreviewPadding: ScalableLength = 20
    /// Space between blocks.
    static let markdownBlockSpacing: ScalableLength = 10
    /// Space between a list item's marker and its text, and between items.
    static let markdownListSpacing: ScalableLength = 6
    /// Width of the column holding a list item's marker (bullet, number or check box).
    static let markdownListMarkerWidth: ScalableLength = 22
    /// Width of a block quote's bar.
    static let markdownQuoteBarWidth: CGFloat = 3
    /// Space between a block quote's bar and its text.
    static let markdownQuoteInset: ScalableLength = 12
    /// Padding inside a code block.
    static let markdownCodePadding: ScalableLength = 10
    /// Corner radius of code blocks.
    static let markdownCodeCornerRadius: CGFloat = 6
    /// Horizontal and vertical padding of a table cell.
    static let markdownTableCellHorizontalPadding: ScalableLength = 8
    static let markdownTableCellVerticalPadding: ScalableLength = 4
    /// Hairline of rules, table grid and code block borders.
    static let markdownHairline: CGFloat = 1
    /// Space between the image-not-loaded mark and the alt text.
    static let markdownImageMarkSpacing: ScalableLength = 4

    /// Padding of the image preview's toolbar.
    static let imagePreviewToolbarPadding: ScalableLength = 6
    /// Space between the toolbar's controls.
    static let imagePreviewToolbarSpacing: ScalableLength = 8
    /// Padding around the image when it is fitted to the area.
    static let imagePreviewPadding: CGFloat = 16
    /// Side of one square of the transparency checkerboard.
    static let imagePreviewCheckerSize: CGFloat = 8
}
