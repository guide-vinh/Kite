import CoreGraphics

/// The overflowing rail's split (UX2-16, pure): how many tiles it shows, always whole, and how many the "+N" control
/// under them counts. The rail shows the first tiles in rail order that fit `available` points with the stack's top
/// padding, row gaps and bottom padding; it never shows a tile cut by the edge (Lead review: a cut tile under "+N" read
/// as a defect). Every other open project is behind "+N", which opens the project switcher.
struct ProjectRailOverflow: Equatable {
    /// The tiles shown, from the first in rail order.
    let shownCount: Int
    /// The open projects not shown: the "+N" count.
    let hiddenCount: Int

    init(shownCount: Int, hiddenCount: Int) {
        self.shownCount = shownCount
        self.hiddenCount = hiddenCount
    }

    /// Half a point of slack, so a tile that ends exactly on the edge after rounding still counts as fitting.
    private static let tolerance: CGFloat = 0.5

    init(total: Int, available: CGFloat, top: CGFloat, rowHeight: CGFloat, gap: CGFloat, bottom: CGFloat) {
        let count = max(total, 0)
        let room = available - top - bottom + gap + Self.tolerance
        let step = rowHeight + gap
        let fitting = step > 0 && room > 0 ? Int((room / step).rounded(.down)) : 0
        shownCount = min(count, max(fitting, 0))
        hiddenCount = count - shownCount
    }
}
