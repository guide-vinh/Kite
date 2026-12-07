import CoreGraphics

/// Sizes of the menu bar's AI sessions panel (steps 51, 52). Scalable lengths follow the UI text size (ADR 0036).
extension Layout {
    /// The panel's width: room for a row's name, state chip and time on one line (step 52).
    static let menuBarPanelWidth: ScalableLength = 360
    /// How many session rows the list shows before it scrolls: a half row, so the cut at the bottom falls mid-row and
    /// reads as more to come (with the fade, `MenuBarScrollCue`).
    static let menuBarListVisibleRows: CGFloat = 7.5
    /// The tallest the session list grows before it scrolls: `menuBarListVisibleRows` rows plus the top inset.
    static let menuBarListMaxHeight = ScalableLength(menuBarRowHeight.base * menuBarListVisibleRows) +
        menuBarSectionInset
    /// Space above the first and below the last item of the list and of the footer.
    static let menuBarSectionInset: ScalableLength = 6
    /// A project's header row ("project · branch", one line).
    static let menuBarGroupHeaderHeight: ScalableLength = 24
    /// The divider row before a group whose header is left out (`MenuBarSessionGroup.showsHeader`), so its row does
    /// not read as part of the group above.
    static let menuBarGroupDividerHeight: ScalableLength = 9
    /// A session row: its name line (with the state chip) over its context line. Fixed, so the list's height is known
    /// before it draws (the panel is sized to its content before it shows).
    static let menuBarRowHeight: ScalableLength = 46
    /// Gap between the items of a row's line (name, chip, time; the context bar, its text and a header-less group's
    /// branch).
    static let menuBarRowItemGap: ScalableLength = 6
    /// The state chip's height and its text's side padding.
    static let menuBarChipHeight: ScalableLength = 16
    static let menuBarChipPadding: ScalableLength = 6
    /// The widest a row's branch grows (at the end of line 2, under the time, only in a group without a header);
    /// longer names are cut at their end.
    static let menuBarBranchMaxWidth: ScalableLength = 96
    /// The least width a branch is shown in, on a row or in a header (`MenuBarLineSplit`): with less left beside the
    /// line's text, the branch is hidden rather than clipped to a letter or two. The text never yields to it.
    static let menuBarBranchMinWidth: ScalableLength = 40
    /// The widest a group header's " · branch" grows after the project name; longer branches are cut at their end.
    static let menuBarHeaderBranchMaxWidth: ScalableLength = 160
    /// The context bar on a row's second line.
    static let menuBarContextBarWidth: ScalableLength = 28
    static let menuBarContextBarHeight: ScalableLength = 4
    /// The context sparkline after the bar (G6): its box, from no context at the bottom to the full window at the top,
    /// and its line.
    static let menuBarContextSparklineWidth: ScalableLength = 36
    static let menuBarContextSparklineHeight: ScalableLength = 11
    static let menuBarContextSparklineLineWidth: ScalableLength = 1.5
    /// Between the near-the-window warning's glyph and its text (G6).
    static let menuBarNearWindowGlyphGap: ScalableLength = 3
    /// Gap between a session row's title and its state line.
    static let menuBarRowLineGap: ScalableLength = 2
    /// The column of a row's leading mark (the sparkle with its "working" ring) and of a footer item's symbol.
    static let menuBarMarkColumnWidth: ScalableLength = 18
    /// The "working" ring around a row's mark, and Codex's glyph inside it (`Typography.menuBarCodexMark`).
    static let menuBarMarkRingSize: ScalableLength = 18
    static let menuBarCodexGlyphSize: ScalableLength = 8
    /// Gap between the mark column and the text.
    static let menuBarMarkGap: ScalableLength = 8
    /// A footer item's least height (New AI Session, Open Kite); the disabled one grows by its hint line.
    static let menuBarFooterItemHeight: ScalableLength = 28
    /// Space above and below a footer item's text.
    static let menuBarFooterItemVerticalPadding: ScalableLength = 5
    /// Point size of a footer item's symbol.
    static let menuBarFooterGlyphSize: ScalableLength = 12
    /// The ring on the edge of the plate of the item with the keyboard's focus, in points.
    static let menuBarFocusRingWidth: CGFloat = 2
    /// How far a scrolling list's edge fades (the cue that it scrolls, `MenuBarScrollCue`): most of a row's first
    /// line, so a row cut at the edge reads as more to come.
    static let menuBarScrollFadeHeight: ScalableLength = 28
    /// The empty state's height.
    static let menuBarEmptyHeight: ScalableLength = 64
    /// The panel's account usage: a limit window's row and its fixed columns (the bar takes the rest).
    static let menuBarUsageRowHeight: ScalableLength = 22
    static let menuBarUsageTitleWidth: ScalableLength = 48
    static let menuBarUsagePercentWidth: ScalableLength = 50
    static let menuBarUsageResetWidth: ScalableLength = 124
    /// The usage beside the menu bar icon, in points (the menu bar has one text size): its gap to the icon, its font
    /// size, and its opacity, also while a session needs the user. Near a limit it is fully opaque.
    static let menuBarUsageGap: CGFloat = 3
    static let menuBarUsageFontSize: CGFloat = 12
    static let menuBarUsageOpacity: CGFloat = 0.85
    static let menuBarUsageDimmedOpacity: CGFloat = 0.68
    /// Gap between the menu bar (the icon's bottom edge) and the panel's top edge, in points.
    static let menuBarPanelGap: CGFloat = 4
    /// Least distance between the panel and the screen's side edges, in points.
    static let menuBarPanelScreenMargin: CGFloat = 8
}
