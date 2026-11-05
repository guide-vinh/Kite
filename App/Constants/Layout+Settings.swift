import CoreGraphics

/// Sizes of the Settings window: its tabs, the theme preview cards and the terminal preview.
extension Layout {
    // MARK: Window

    /// Width of every Settings tab's content (fits three theme cards and the longest Vietnamese labels).
    static let settingsContentWidth: CGFloat = 720
    /// Padding around a Settings tab's content.
    static let settingsContentPadding: CGFloat = 20
    /// Vertical gap between the groups of a Settings tab.
    static let settingsSectionSpacing: CGFloat = 20

    // MARK: Keymap table

    /// Height of the Keymap tab's scrolling shortcut table (about 14 rows).
    static let keymapTableHeight: CGFloat = 392
    /// Minimum height of one row of the shortcut table.
    static let keymapRowHeight: CGFloat = 28
    /// Minimum width of the shortcut column (the longest key text, e.g. "⌃⇧⇥", right-aligned).
    static let keymapShortcutColumnWidth: CGFloat = 72

    // MARK: Theme cards

    /// Where the "Theme" label's baseline sits below the top of the card grid.
    static let themeGridLabelBaselineOffset: CGFloat = 16
    /// Gap between theme cards, both ways.
    static let themeCardSpacing: CGFloat = 16
    /// Width of a theme card's window thumbnail.
    static let themeThumbnailWidth: CGFloat = 172
    /// Height of a theme card's window thumbnail.
    static let themeThumbnailHeight: CGFloat = 108
    /// Corner radius of the thumbnail (and of the selection ring around it).
    static let themeThumbnailCornerRadius: CGFloat = 8
    /// Width of the accent ring around the selected card's thumbnail.
    static let themeSelectionRingWidth: CGFloat = 2.5
    /// Gap between the ring and the thumbnail.
    static let themeSelectionRingGap: CGFloat = 3
    /// Gap between the thumbnail and the theme name under it.
    static let themeCardCaptionSpacing: CGFloat = 8
    /// Point size of the check mark on the selected card.
    static let themeCheckmarkSize: CGFloat = 16
    /// How far the check mark sits outside the ring's top-trailing corner (both ways).
    static let themeCheckmarkOffset: CGFloat = 5

    // MARK: Thumbnail drawing (a miniature project window)

    /// Height of the thumbnail's title bar strip.
    static let thumbnailTitleBarHeight: CGFloat = 14
    /// Share of the thumbnail width taken by the sidebar.
    static let thumbnailSidebarFraction: CGFloat = 0.34
    /// Share of the content column's height taken by the terminal strip.
    static let thumbnailTerminalFraction: CGFloat = 0.45
    /// Inset of the bars from the edges of their area.
    static let thumbnailInset: CGFloat = 6
    /// Height of one miniature tree or terminal row.
    static let thumbnailRowHeight: CGFloat = 10
    /// Height of a "text" bar inside a row.
    static let thumbnailBarHeight: CGFloat = 4
    /// Corner radius of the "text" bars and the selection bar.
    static let thumbnailBarCornerRadius: CGFloat = 2
    /// Diameter of the accent dot (and of the traffic-light dots) in the title bar strip.
    static let thumbnailDotSize: CGFloat = 5
    /// Gap between the title bar dots.
    static let thumbnailDotSpacing: CGFloat = 3
    /// Window-control dots drawn at the leading end of the title bar strip.
    static let thumbnailWindowControlCount = 3
    /// Widths of the miniature tree rows, as shares of the sidebar's inner width (the second row is selected).
    static let thumbnailTreeRowWidths: [CGFloat] = [0.7, 0.85, 0.55, 0.65]
    /// Index of the selected miniature tree row.
    static let thumbnailSelectedRow = 1
    /// Widths of the miniature content lines, as shares of the content column's inner width.
    static let thumbnailContentLineWidths: [CGFloat] = [0.5, 0.75, 0.6]
    /// Widths of the coloured terminal "text" bars, as shares of the terminal strip's inner width.
    static let thumbnailTerminalBarWidths: [CGFloat] = [0.45, 0.7, 0.35]

    // MARK: Terminal preview

    /// Padding inside the terminal preview.
    static let terminalPreviewPadding: CGFloat = 12
    /// Corner radius of the terminal preview.
    static let terminalPreviewCornerRadius: CGFloat = 8
    /// Extra space between the preview's lines.
    static let terminalPreviewLineSpacing: CGFloat = 2
}
