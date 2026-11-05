import CoreGraphics

/// Floating Glass chip metrics (`docs/design/floating-glass/spec.md` §2, §9; handoff items 4–6): the editor tab band
/// and its chips, the breadcrumb, the terminal header and its pills, the sidebar header and the navigator.
extension Layout {
    // MARK: Editor tab band (top of the editor panel)

    /// Height of the tab band (`TabStripBackground`) at the top of the editor panel.
    static let editorTabBandHeight: CGFloat = 40
    /// Height of an editor tab chip (centred in the band: 6 pt above and below).
    static let editorTabChipHeight: CGFloat = 28
    /// Where the first chip starts from the band's leading edge.
    static let editorTabBandLeadingInset: CGFloat = 8
    /// Space between two editor tab chips.
    static let editorTabChipSpacing: CGFloat = 2
    /// Padding before a chip's file glyph.
    static let editorTabChipLeadingPadding: CGFloat = 10
    /// Padding after a chip's close button or unsaved dot.
    static let editorTabChipTrailingPadding: CGFloat = 8
    /// Gap between a chip's glyph, title and close button.
    static let editorTabChipInnerGap: CGFloat = 7
    /// Point size of a chip's file glyph.
    static let editorTabIconSize: CGFloat = 14
    /// Point size of a chip's close glyph.
    static let editorTabCloseGlyphSize: CGFloat = 11
    /// Space between the band's trailing icon buttons and its trailing edge.
    static let editorTabBandTrailingInset: CGFloat = 8

    // MARK: Breadcrumb (path bar)

    /// Height of the breadcrumb row under the tab band.
    static let breadcrumbHeight: CGFloat = 24
    /// Space before the first crumb and after the last.
    static let breadcrumbHorizontalInset: CGFloat = 14
    /// Gap between a crumb and the separator chevron.
    static let breadcrumbGap: CGFloat = 5
    /// Point size of the separator chevron.
    static let breadcrumbSeparatorSize: CGFloat = 9
    /// The breadcrumb separators' opacity (Fable review of piece B).
    static let crumbSeparatorOpacity: Double = 0.6

    // MARK: Terminal header (top of the terminal panel)

    /// Height of the terminal header that holds the pills.
    static let terminalHeaderHeight: CGFloat = 36
    /// Height of a terminal pill (6 pt from the panel's top edge).
    static let terminalPillHeight: CGFloat = 24
    /// Where the first pill starts from the header's leading edge.
    static let terminalHeaderLeadingInset: CGFloat = 8
    /// Space between two pills, and between the last pill and "+".
    static let terminalPillSpacing: CGFloat = 2
    /// Horizontal padding inside a pill.
    static let terminalPillHorizontalPadding: CGFloat = 10
    /// Gap between a pill's marker, title and close button.
    static let terminalPillInnerGap: CGFloat = 6
    /// Diameter of the running dot in a pill.
    static let terminalPillDotSize: CGFloat = 7
    /// Point size of the Claude sparkle in a pill (spec §7: 11 pt, `ClaudeBadge`).
    static let terminalPillClaudeGlyphSize: CGFloat = 11
    /// Point size of the New Tab glyph.
    static let terminalNewTabGlyphSize: CGFloat = 14

    // MARK: Sidebar header and navigator

    /// Space between the title row and the project name.
    static let sidebarHeaderTopPadding: CGFloat = 8
    /// Space between the project name and the branch line.
    static let sidebarHeaderLineGap: CGFloat = 2
    /// Gap between the branch line's glyph, HEAD text, counts and operation.
    static let sidebarBranchLineGap: CGFloat = 4
    /// Point size of the branch line's glyph.
    static let sidebarBranchGlyphSize: CGFloat = 11
    /// Space between the branch line and the navigator row.
    static let sidebarHeaderBottomPadding: CGFloat = 10
    /// Leading and trailing inset of the navigator row (spec "x = rail + 8").
    static let sidebarNavigatorInset: CGFloat = 8
    /// Leading inset of the project name and branch line: lined up with the navigator chips' glyphs.
    static let sidebarHeaderLeadingInset: CGFloat = sidebarNavigatorInset + navigatorChipHorizontalPadding
    /// Height of a navigator chip.
    static let navigatorChipHeight: CGFloat = 26
    /// Space between navigator chips.
    static let navigatorChipSpacing: CGFloat = 4
    /// Horizontal padding inside a navigator chip.
    static let navigatorChipHorizontalPadding: CGFloat = 10
    /// Gap between a navigator chip's glyph, label and count badge.
    static let navigatorChipInnerGap: CGFloat = 6
    /// Point size of a navigator chip's glyph.
    static let navigatorGlyphSize: CGFloat = 13
    /// Space under the navigator row.
    static let navigatorBottomPadding: CGFloat = 8
    /// Height (and minimum width) of the Changes count badge.
    static let countBadgeHeight: CGFloat = 16
    /// Horizontal padding inside the count badge.
    static let countBadgeHorizontalPadding: CGFloat = 5

    // MARK: Chip edges

    /// A chip's 1 pt inner edge (`ChipHighlight` raised, `PanelStroke` sunk, `Separator` in High Contrast).
    static let chipEdgeWidth: CGFloat = 1
}
