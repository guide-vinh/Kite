import CoreGraphics

/// How many rail tiles the overflowing rail does not show in full (UX2-16): the count on its "+N" tile, which opens
/// the project switcher. A tile counts as shown only when its whole frame lies in the scroll view's visible band
/// (`visibleTop` … `visibleTop + visibleHeight`, in the tiles' own coordinates), so a tile cut by the bottom (or top)
/// edge counts as hidden. Tiles above the band count too: after a scroll down they are the ones not shown.
enum ProjectRailOverflow {
    /// Half a point of slack, so a tile that ends exactly on the edge after rounding still counts as shown.
    private static let tolerance: CGFloat = 0.5

    static func hiddenCount(rowFrames: [CGRect], visibleTop: CGFloat, visibleHeight: CGFloat) -> Int {
        let top = visibleTop - tolerance
        let bottom = visibleTop + max(visibleHeight, 0) + tolerance
        return rowFrames.filter { $0.minY < top || $0.maxY > bottom }.count
    }
}
