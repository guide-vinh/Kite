import CoreGraphics

/// Sizes of the Chat pane around the Chat view (CHATVIEW, design §9): beside the terminal (B) with its header, the
/// tab bar's toggle and A's "Terminal | Chat" control, and A's footer.
extension Layout {
    /// The pane's share of the tab's width beside the terminal; the terminal keeps the rest.
    static let chatPaneWidthFraction: CGFloat = 0.5
    /// The narrowest the pane and the terminal each get (scaled); below twice this the pane covers the whole area.
    static let chatPaneMinWidth: ScalableLength = 300
    /// Width of the line between the terminal and the pane.
    static let chatPaneDivider: CGFloat = 1
    /// The pane header's height, padding and the space between its items.
    static let chatPaneHeaderHeight: ScalableLength = 30
    static let chatPaneHeaderPadding: ScalableLength = 8
    static let chatPaneHeaderSpacing: ScalableLength = 6
    /// A's footer ("Type in the terminal · ⌃⌘C"): height, padding, space between its symbol and text.
    static let chatInPlaceFooterHeight: ScalableLength = 26
    static let chatInPlaceFooterPadding: ScalableLength = 12
    static let chatInPlaceFooterSpacing: ScalableLength = 6
    /// A's room between the line under the tab bar and the list (LIVE018: the list started flush under the tab bar),
    /// as B's header padding.
    static let chatInPlaceTopInset: ScalableLength = 8
    /// The tab bar's Chat toggle (B): one icon button; A's control: two segments with a symbol and a title each.
    static let chatToggleSegmentPadding: ScalableLength = 8
    static let chatToggleSegmentSpacing: ScalableLength = 4
    static let chatToggleCornerRadius: CGFloat = 6
    static let chatToggleHeight: ScalableLength = 22
    /// Room the tab bar keeps after the pills for the Chat control: B's button, A's two segments (scaled).
    static let chatToggleButtonRoom: ScalableLength = 32
    static let chatSegmentedControlRoom: ScalableLength = 170
}
