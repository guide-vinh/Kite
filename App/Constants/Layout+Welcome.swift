import CoreGraphics

/// The Floating Glass Welcome window (`docs/design/floating-glass/spec.md` §2, handoff item 11): 740 × 460 on the
/// shell, a 424 pt brand column and the recent projects as a floating card.
extension Layout {
    // MARK: Window

    /// The Welcome window's fixed width.
    static let welcomeWindowWidth: ScalableLength = 740
    /// The Welcome window's fixed height.
    static let welcomeWindowHeight: ScalableLength = 460

    // MARK: Brand column

    /// Width of the brand column (the recents card starts `panelGutter` after it).
    static let welcomeBrandColumnWidth: ScalableLength = 424
    /// Side padding of the brand column's contents (the Open Folder… button spans the rest).
    static let welcomeBrandSidePadding: ScalableLength = 40
    /// Space between the traffic-light row and the app icon (Fable's piece D review: 70, so the brand stack sits
    /// lower and the column's rhythm matches the recents card).
    static let welcomeIconTopPadding: ScalableLength = 70
    /// The app icon (no shadow: it rests on the glow).
    static let welcomeIconSize: ScalableLength = 104
    /// Space between the icon and the title.
    static let welcomeIconTitleGap: ScalableLength = 18
    /// Space between the title and the tagline.
    static let welcomeTitleTaglineGap: ScalableLength = 6
    /// Space between the tagline and the version line.
    static let welcomeTaglineVersionGap: ScalableLength = 4
    /// Height of the Open Folder… button.
    static let welcomeButtonHeight: ScalableLength = 36
    /// Space between the button's glyph and title.
    static let welcomeButtonInnerGap: ScalableLength = 8
    /// Space between the button and the key cap hint under it.
    static let welcomeButtonHintGap: ScalableLength = 12
    /// Space between the ⌘O key cap and the drop hint.
    static let welcomeHintGap: ScalableLength = 6
    /// Space under the key cap hint (to the window's bottom edge).
    static let welcomeBottomPadding: ScalableLength = 24

    // MARK: Recents card

    /// Width of the recents card.
    static let welcomeRecentsWidth: ScalableLength = 300
    /// Height of the recents card's header ("Recent Projects" and the menu).
    static let welcomeRecentsHeaderHeight: ScalableLength = 38
    /// Side inset of the header's title and menu inside the card.
    static let welcomeRecentsHeaderInset: ScalableLength = 16
    /// Inset of the rows from the card's sides.
    static let welcomeRecentsRowInset: ScalableLength = 8
    /// Height of one recent project row.
    static let recentRowHeight: ScalableLength = 48
    /// Padding inside a row (before the avatar, after the text).
    static let recentRowPadding: ScalableLength = 8
    /// Space between the avatar and the name.
    static let recentRowAvatarGap: ScalableLength = 10
    /// The project's rail avatar in a row.
    static let recentAvatarSize: ScalableLength = 28
    /// Space between the name and the path.
    static let recentRowLineGap: ScalableLength = 1
    /// Space between the branch glyph and the branch name, and before the branch (trailing) after the name column.
    static let recentBranchGap: ScalableLength = 4
    /// The branch line's widest share of the row: a long name is truncated at its tail (Fable: "feature/pro…").
    static let recentBranchMaxWidth: ScalableLength = 110
    /// The menu glyph's hit area (24 × 24 icon button).
    static let welcomeRecentsMenuSize: ScalableLength = 24
    /// Size of the warning badge on a missing project's avatar.
    static let missingBadgeSize: ScalableLength = 14
    /// Point size of the warning glyph inside that badge.
    static let missingBadgeGlyphSize: ScalableLength = 8
    /// How far that badge hangs past the avatar's bottom-right corner in a Welcome row or a project switcher row (the
    /// same avatar), on both axes: the disc then clears the widest initials and stays inside the avatar-to-name gap.
    static let recentMissingBadgeOverhang: ScalableLength = 6
    /// Opacity of a missing project's avatar (spec §9: 0.4; its name and "Folder not found" stay full).
    static let missingProjectOpacity: Double = 0.4

    // MARK: Drop

    /// Width of the accent ring drawn around the window while a folder is dragged over it.
    static let welcomeDropRingWidth: CGFloat = 2
}
