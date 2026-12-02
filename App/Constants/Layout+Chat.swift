import CoreGraphics

/// Sizes of the Chat view (CHATVIEW, design §5): a read-only list of a Claude Code session's items.
extension Layout {
    /// Padding around the list's content, left and right.
    static let chatHorizontalPadding: ScalableLength = 14
    /// Space above and below each row.
    static let chatRowVerticalPadding: ScalableLength = 5
    /// Space between the parts of one row (text, images, details).
    static let chatRowSpacing: ScalableLength = 6
    /// Padding inside the user's prompt bubble.
    static let chatBubblePadding: ScalableLength = 10
    /// Corner radius of the user's prompt bubble.
    static let chatBubbleCornerRadius: CGFloat = 12
    /// Space left of the bubble at least, so it reads as the user's side.
    static let chatBubbleLeadingInset: ScalableLength = 40
    /// Longest side of an image thumbnail in a row (points, scaled), and its smallest side for tiny images.
    static let chatThumbnailMaxSide: ScalableLength = 220
    static let chatThumbnailMinSide: ScalableLength = 24
    /// Aspect ratio of a thumbnail whose pixel size is not known (width / height).
    static let chatThumbnailUnknownAspect: CGFloat = 4.0 / 3.0
    /// Corner radius and border of image thumbnails.
    static let chatThumbnailCornerRadius: CGFloat = 6
    static let chatHairline: CGFloat = 1
    /// Space between thumbnails.
    static let chatThumbnailSpacing: ScalableLength = 6
    /// Width of a tool row's chevron and icon columns.
    static let chatToolChevronWidth: ScalableLength = 12
    static let chatToolIconWidth: ScalableLength = 18
    /// Space between a tool row's parts.
    static let chatToolSpacing: ScalableLength = 6
    /// Indent of a tool row's details under its name (chevron + icon + spacing).
    static let chatToolDetailIndent: ScalableLength = 36
    /// Padding inside a tool row's input, result and diff boxes.
    static let chatDetailPadding: ScalableLength = 8
    /// Corner radius of a tool row's boxes.
    static let chatDetailCornerRadius: CGFloat = 6
    /// Tallest a loaded "Show all" result gets before it scrolls inside its box.
    static let chatFullResultMaxHeight: ScalableLength = 360
    /// Width of a diff line's +/− column.
    static let chatDiffMarkerWidth: ScalableLength = 14
    /// Space between the compaction divider's rules and its label.
    static let chatDividerSpacing: ScalableLength = 8
    /// Padding of the "New messages" pill, its distance from the list's bottom edge.
    static let chatPillHorizontalPadding: ScalableLength = 12
    static let chatPillVerticalPadding: ScalableLength = 5
    static let chatPillBottomInset: ScalableLength = 12
    /// Padding of the notice bar (truncated, file removed) and the working footer.
    static let chatBarPadding: ScalableLength = 8
    /// Space between the working footer's spinner and its text.
    static let chatFooterSpacing: ScalableLength = 6
    /// Padding and spacing of an empty or error state.
    static let chatStatePadding: ScalableLength = 24
    static let chatStateSpacing: ScalableLength = 10
    /// Widest an empty or error state's text runs.
    static let chatStateMaxWidth: ScalableLength = 420
    /// A row is "at the bottom" when its end is within this many points of the list's end (follow mode).
    static let chatFollowSlack: CGFloat = 24
    /// The height a Chat row is drawn at until it is measured (`ChatDeferredRows`, before any row was measured).
    static let chatRowEstimatedHeight: CGFloat = 44
}
