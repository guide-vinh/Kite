import CoreGraphics

/// Floating Glass chip metrics (`docs/design/floating-glass/spec.md` §2, §9; handoff items 4–6): the editor tab band
/// and its chips, the breadcrumb, the terminal header and its pills, the sidebar header and the navigator. The
/// `ScalableLength`s follow the UI text size (`UIScale.length(_:)`).
extension Layout {
    // MARK: Editor tab band (top of the editor panel)

    /// Height of the tab band (`TabStripBackground`) at the top of the editor panel.
    static let editorTabBandHeight: ScalableLength = 40
    /// Height of an editor tab chip (centred in the band: 6 pt above and below).
    static let editorTabChipHeight: ScalableLength = 28
    /// Where the first chip starts from the band's leading edge.
    static let editorTabBandLeadingInset: ScalableLength = 8
    /// Space between two editor tab chips.
    static let editorTabChipSpacing: ScalableLength = 2
    /// Padding before a chip's file glyph.
    static let editorTabChipLeadingPadding: ScalableLength = 10
    /// Padding after a chip's close button or unsaved dot.
    static let editorTabChipTrailingPadding: ScalableLength = 8
    /// Gap between a chip's glyph, title and close button.
    static let editorTabChipInnerGap: ScalableLength = 7
    /// Gap between a chip's file name and its folder hint (`EditorTabFolderHint`).
    static let editorTabHintGap: ScalableLength = 4
    /// The folder hint's layout priority under the name's (0): the hint gives way first.
    static let editorTabHintPriority: Double = -1
    /// Point size of a chip's file glyph.
    static let editorTabIconSize: ScalableLength = 14
    /// Point size of a chip's close glyph.
    static let editorTabCloseGlyphSize: ScalableLength = 11
    /// Space between the band's trailing icon buttons and its trailing edge.
    static let editorTabBandTrailingInset: ScalableLength = 8

    // MARK: Breadcrumb (path bar)

    /// Height of the breadcrumb row under the tab band.
    static let breadcrumbHeight: ScalableLength = 24
    /// Space before the first crumb and after the last.
    static let breadcrumbHorizontalInset: ScalableLength = 14
    /// Gap between a crumb and the separator chevron.
    static let breadcrumbGap: ScalableLength = 5
    /// Point size of the separator chevron.
    static let breadcrumbSeparatorSize: ScalableLength = 9
    /// The breadcrumb separators' opacity (Fable review of piece B).
    static let crumbSeparatorOpacity: Double = 0.6

    // MARK: Terminal header (top of the terminal panel)

    /// Height of the terminal header that holds the pills.
    static let terminalHeaderHeight: ScalableLength = 36
    /// Height of a terminal pill (6 pt from the panel's top edge).
    static let terminalPillHeight: ScalableLength = 24
    /// Where the first pill starts from the header's leading edge.
    static let terminalHeaderLeadingInset: ScalableLength = 8
    /// Space between two pills, and between the last pill and "+".
    static let terminalPillSpacing: ScalableLength = 2
    /// The floor of every pill's width (UX2-02, step 50 W5): a short title ("zsh", "tab 2") keeps its natural width
    /// instead of being padded to `terminalTabMinWidth`, inline and while the strip scrolls.
    static let terminalTabInlineMinWidth: ScalableLength = 64
    /// Horizontal padding inside a pill.
    static let terminalPillHorizontalPadding: ScalableLength = 10
    /// Gap between a pill's marker, title and close button.
    static let terminalPillInnerGap: ScalableLength = 6
    /// Diameter of the running dot in a pill.
    static let terminalPillDotSize: ScalableLength = 7
    /// Point size of the Claude sparkle in a pill (spec §7: 11 pt, `ClaudeBadge`).
    static let terminalPillClaudeGlyphSize: ScalableLength = 11
    /// Peak opacity of the accent wash over a terminal pill when its bell flashes (`TerminalBellFlashOverlay`).
    static let terminalBellFlashPeakOpacity: Double = 0.32
    /// Point size of the New Tab glyph.
    static let terminalNewTabGlyphSize: ScalableLength = 14
    /// The room the header's buttons take after the pills while the strip scrolls: "+", New AI Session without its
    /// agent chevron (hidden then, step 50 W5; a right-click on the sparkle still opens the agent menu) and Maximize
    /// Terminal, each with its gap.
    static let terminalHeaderCompactButtonsWidth: ScalableLength =
        iconButtonSize + terminalPillSpacing + iconButtonSize + terminalPillSpacing + iconButtonSize +
        terminalPillSpacing
    /// The room the header's buttons take after the inline pills: the compact buttons plus the agent chevron right
    /// after the sparkle (step 50 A2).
    static let terminalHeaderButtonsWidth: ScalableLength = terminalHeaderCompactButtonsWidth +
        terminalAgentChevronWidth
    /// Added to a pill's measured natural width (`TerminalPillMeasure`) so that rounding in the drawn text never
    /// truncates a title that fits.
    static let terminalPillWidthSlack: CGFloat = 1
    /// The extra room the maximized header's bell button (`TerminalBellJumpButton`) takes after Maximize, with its gap.
    static let terminalHeaderBellButtonWidth: ScalableLength = iconButtonSize + terminalPillSpacing
    /// The extra room the header's Show Terminals as Tabs button (`TerminalLayoutButton`) takes, with its gap.
    static let terminalHeaderLayoutButtonWidth: ScalableLength = iconButtonSize + terminalPillSpacing
    /// The extra room the header's Hide button (`TerminalHideButton`) takes, with its gap.
    static let terminalHeaderHideButtonWidth: ScalableLength = iconButtonSize + terminalPillSpacing
    /// Width of the fade at an edge of the overflowing terminal strip past which pills are hidden
    /// (`TerminalStripEdgeFade`).
    static let terminalStripFadeWidth: ScalableLength = 24
    /// The room the overflowing strip's overflow button (`TerminalTabOverflowMenu`, a 24 × 24 icon button) takes
    /// right after the pills' viewport, with its gap; it comes out of the viewport.
    static let terminalHeaderOverflowButtonWidth: ScalableLength = iconButtonSize + terminalPillSpacing
    /// Point size of the overflow button's chevron.
    static let terminalOverflowChevronSize: ScalableLength = 8
    /// The smallest the overflow button's count may shrink to (a two-digit count still fits the button's label room,
    /// `terminalOverflowLabelWidth(at:)`).
    static let terminalOverflowCountMinimumScale: CGFloat = 0.6
    /// The clear space the overflow button's label ("«N" / "»N") keeps from each side of its 24 pt slot: the gap the
    /// strip keeps between a pill and the next control, so the label never reads as touching a pill (brief 43 Peer 8).
    static let terminalOverflowLabelInset: ScalableLength = terminalPillSpacing

    /// The width the overflow button's label may take at `scale`: its slot minus the inset on both sides.
    static func terminalOverflowLabelWidth(at scale: UIScale) -> CGFloat {
        scale.length(iconButtonSize) - 2 * scale.length(terminalOverflowLabelInset)
    }

    // MARK: Sidebar header and navigator

    /// Space between the title row and the project name.
    static let sidebarHeaderTopPadding: ScalableLength = 8
    /// Space between the project name and the branch button (git spec §1).
    static let sidebarHeaderLineGap: ScalableLength = 1
    /// Gap between the branch line's glyph, HEAD text, counts and operation.
    static let sidebarBranchLineGap: ScalableLength = 4
    /// Point size of the branch line's glyph.
    static let sidebarBranchGlyphSize: ScalableLength = 11
    /// Space between the branch line and the navigator row.
    static let sidebarHeaderBottomPadding: ScalableLength = 10
    /// Leading and trailing inset of the navigator row (spec "x = rail + 8").
    static let sidebarNavigatorInset: ScalableLength = 8
    /// Leading inset of the project name and branch line: lined up with the navigator chips' glyphs.
    static let sidebarHeaderLeadingInset: ScalableLength = sidebarNavigatorInset + navigatorChipHorizontalPadding
    /// Height of a navigator chip.
    static let navigatorChipHeight: ScalableLength = 26
    /// Space between navigator chips.
    static let navigatorChipSpacing: ScalableLength = 4
    /// Horizontal padding inside a navigator chip.
    static let navigatorChipHorizontalPadding: ScalableLength = 10
    /// Gap between a navigator chip's glyph, label and count badge.
    static let navigatorChipInnerGap: ScalableLength = 6
    /// Point size of a navigator chip's glyph.
    static let navigatorGlyphSize: ScalableLength = 13
    /// Space under the navigator row.
    static let navigatorBottomPadding: ScalableLength = 8
    /// Height (and minimum width) of the Changes count badge.
    static let countBadgeHeight: ScalableLength = 16
    /// Horizontal padding inside the count badge.
    static let countBadgeHorizontalPadding: ScalableLength = 5
    /// The side padding of a count badge in a row too narrow for the regular one (brief 30 G2).
    static let countBadgeCompactPadding: ScalableLength = 2

    // MARK: Chip edges

    /// A chip's 1 pt inner edge (`ChipHighlight` raised, `PanelStroke` sunk, `Separator` in High Contrast).
    static let chipEdgeWidth: CGFloat = 1

    // MARK: Measuring

    /// Half a point: what layout rounding may add to a measured width. Below it, two widths count as equal (a frozen
    /// strip still fits, a text is not truncated).
    static let measureTolerance: CGFloat = 0.5
}
