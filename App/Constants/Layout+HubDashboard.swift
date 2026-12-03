import CoreGraphics

/// Sizes of the Coordinator dashboard, the side panel beside the hub window's terminal (HUBV2, option A).
extension Layout {
    /// The panel's width before the user drags it, and its bounds (a drag is clamped to them).
    static let hubDashboardDefaultWidth: CGFloat = 392
    static let hubDashboardMinWidth: CGFloat = 300
    static let hubDashboardMaxWidth: CGFloat = 560
    /// The narrowest the workspace beside the panel may get; below it plus the panel's minimum the panel steps aside
    /// (`HubDashboardPlacement`) until the window is wide enough again.
    static let hubDashboardWorkspaceMinWidth: CGFloat = 520
    /// The drag strip on the panel's leading edge (in the shell's gutter).
    static let hubDashboardResizeHandleWidth: CGFloat = 8
    /// Padding inside the panel and its cards, and the room between sections and between cards.
    static let hubDashboardPadding: ScalableLength = 14
    static let hubDashboardCardPadding: ScalableLength = 12
    static let hubDashboardSectionSpacing: ScalableLength = 14
    static let hubDashboardCardSpacing: ScalableLength = 10
    /// The header's vertical padding and the footer's height.
    static let hubDashboardHeaderPadding: ScalableLength = 10
    static let hubDashboardFooterHeight: ScalableLength = 30
    /// A row: padding, the room between the mark and the text, between lines, and between items on a line.
    static let hubDashboardRowPadding: ScalableLength = 8
    static let hubDashboardRowSpacing: ScalableLength = 8
    static let hubDashboardLineSpacing: ScalableLength = 3
    static let hubDashboardItemSpacing: ScalableLength = 6
    /// The actions line's indent under a row (past the mark).
    static let hubDashboardActionsIndent: ScalableLength = 30
    /// The avatar on a decision card, and its corner and initials share of its size.
    static let hubDashboardAvatarSize: ScalableLength = 16
    static let hubDashboardAvatarCornerShare: CGFloat = 0.25
    static let hubDashboardAvatarInitialsShare: CGFloat = 0.5
    /// The decision card's fill: the sun's soft fill at this opacity, with a full-strength edge.
    static let hubDashboardDecisionFillOpacity: CGFloat = 0.45
    static let hubDashboardDecisionStroke: CGFloat = 1
}

extension Layout {
    /// How far one VoiceOver increment or decrement of the resize handle moves the panel's edge.
    static let hubDashboardResizeStep: CGFloat = 40
    /// The narrow window's strip: its width, and its badge's minimum width.
    static let hubDashboardStripWidth: ScalableLength = 30
}
