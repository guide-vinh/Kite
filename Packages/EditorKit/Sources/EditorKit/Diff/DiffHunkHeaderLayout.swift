import CoreGraphics

/// Where a hunk header's accessory (its Stage / Unstage / Discard chips) sits and how much of the `@@` text stays
/// visible. Pure: the column passes its numbers in, so the rule is tested without a view.
///
/// The text starts at x 0 of the column; the accessory ends at `visibleMaxX` (its own view holds its padding). With
/// titles (`fullWidth`) when text and accessory fit side by side, glyphs only (`compactWidth`) otherwise. The text is
/// cut with an ellipsis at the accessory's leading edge, so it never runs under the chips.
struct DiffHunkHeaderLayout: Equatable {
    let isCompact: Bool
    let accessoryX: CGFloat
    let accessoryWidth: CGFloat
    /// The widest the header text may be drawn, from x 0.
    let textLimit: CGFloat

    init(textWidth: CGFloat, visibleMaxX: CGFloat, fullWidth: CGFloat, compactWidth: CGFloat) {
        isCompact = textWidth + fullWidth > visibleMaxX
        accessoryWidth = isCompact ? compactWidth : fullWidth
        accessoryX = visibleMaxX - accessoryWidth
        textLimit = max(0, accessoryX)
    }

    /// Whether the text must be cut to `textLimit`.
    func cuts(textWidth: CGFloat) -> Bool {
        textWidth > textLimit
    }
}
