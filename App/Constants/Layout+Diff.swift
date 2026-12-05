import CoreGraphics

/// Sizes of the diff tab (`docs/design/git/spec.md` §7).
extension Layout {
    /// The header under the tab band (spec: 32).
    static let diffHeaderHeight: ScalableLength = 32
    /// Gap between the header's parts.
    static let diffHeaderGap: ScalableLength = 8
    /// A line of the diff (spec: 19).
    static let diffRowHeight: ScalableLength = 19
    /// A hunk header (spec: 24).
    static let diffHunkRowHeight: ScalableLength = 24
    /// The gutter bar (spec: 3).
    static let diffBarWidth: ScalableLength = 3
    /// One line-number column (spec: 36).
    static let diffNumberColumnWidth: ScalableLength = 36
    /// Gap after a line number, inside its column.
    static let diffNumberTrailingInset: ScalableLength = 6
    /// The sign column (spec: 20).
    static let diffSignColumnWidth: ScalableLength = 20
    /// A word emphasis plate's radius (spec: r3).
    static let diffEmphasisRadius: ScalableLength = 3
    /// Space after the longest line.
    static let diffTrailingInset: ScalableLength = 16
    /// A row is at least this many times the code font's size, plus `diffRowFontPadding`, so a large Settings font
    /// fits.
    static let diffRowFontFactor = 1.2
    static let diffRowFontPadding = 2.0
    /// The view toggle and the chip (spec: 22).
    static let diffControlHeight: ScalableLength = 22
    /// Inner padding of the toggle's track.
    static let diffToggleInset: ScalableLength = 2
    /// Horizontal padding of a toggle item.
    static let diffToggleItemPadding: ScalableLength = 10
    /// Horizontal padding of the header's chip.
    static let diffChipPadding: ScalableLength = 8
    /// Gap between the chip's glyph and title.
    static let diffChipGap: ScalableLength = 5
    /// Horizontal padding and height of a note pill.
    static let diffNotePadding: ScalableLength = 6
    static let diffNoteHeight: ScalableLength = 18
    /// The tab chip's "diff" tag.
    static let diffTabTagPadding: ScalableLength = 5
    static let diffTabTagHeight: ScalableLength = 16
    /// Line numbers and hunk headers (spec: 11.5), for the AppKit lines.
    static let diffNumberFontSize: ScalableLength = 11.5
    static let diffHunkFontSize: ScalableLength = 11.5
    /// The width of the header's rename arrow.
    static let diffRenameArrowSize: ScalableLength = 10
    /// A hunk header's chip (HUNKS): inside the 24 pt hunk row, 3 pt above and below.
    static let diffHunkChipHeight: ScalableLength = 18
    /// Between two hunk chips.
    static let diffHunkChipGap: ScalableLength = 6
    /// Between the `@@` text (or its ellipsis) and the first hunk chip.
    static let diffHunkChipsLead: ScalableLength = 12
    /// After the last hunk chip, from the column's visible trailing edge.
    static let diffHunkChipsTrailing: ScalableLength = 8
    /// Horizontal padding of a glyph-only hunk chip.
    static let diffHunkCompactChipPadding: ScalableLength = 5
    /// The hunk discard card's preview strip: one changed line.
    static let hunkDiscardPreviewRowHeight: ScalableLength = 18
}
