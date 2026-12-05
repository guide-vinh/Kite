import CoreGraphics

/// Sizes of the Changes panel and the discard card (`docs/design/git/spec.md` §4, §5).
extension Layout {
    /// A section header (spec: 24).
    static let changeSectionHeaderHeight: ScalableLength = 24
    /// The status letter's column (spec: 12; a conflict's 16 pt plate is `statusBadgeSize`).
    static let changeLetterColumn: ScalableLength = 12
    /// Where a sidebar list (`.sidebar` style, `sidebarRowInsets`) starts a row's content, from the list's leading
    /// edge: AppKit's own row inset, the same at every text size (`SidebarListContentInsetTests`). A Changes row's
    /// status letter column starts here, and so does the icon of a "This session" notice above the list.
    static let sidebarListContentInset: CGFloat = 16
    /// The "Nothing staged" note's text, after the list's own inset (it was a section header's title padding, level
    /// with the rows' letters, measured on the renders).
    static let changeHeaderLeadingPadding: ScalableLength = 2
    /// A section header shown as its section's first row (`SectionHeaderRow`): its title's and link's padding. A row
    /// sits 2 pt further in on the leading side and 14 pt further in on the trailing side than a List section header,
    /// so these keep the title and the link where the section header had them (renders before/after, 2026-12-05).
    static let sectionHeaderRowLeadingPadding: ScalableLength = 0
    static let sectionHeaderRowTrailingPadding: ScalableLength = 4
    /// A row action's square (spec: 20).
    static let changeActionSize: ScalableLength = 20
    /// Gap between two row actions.
    static let changeActionGap: ScalableLength = 2
    /// A destructive button while pressed.
    static let destructiveButtonPressedOpacity: Double = 0.8
    /// Width of the discard card (spec: 440).
    static let discardCardWidth: ScalableLength = 440
    /// Point size of the chevron in a linked worktree's Changes filter pull-down (G5-C).
    static let changesFilterChevronSize: ScalableLength = 9
}
