import CoreGraphics

/// What a switch card's scrolling part may do (`PopupCardScroller`): the height it may take and where it reports the
/// height it took.
struct BranchCardScroll {
    let maxHeight: CGFloat
    let onHeightChange: (CGFloat) -> Void
}
