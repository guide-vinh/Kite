import CoreGraphics

/// How tall Search Everywhere's All list may be so that its bottom edge never leaves a section's header on its own.
/// Pure.
enum SearchEverywhereListLayout {
    /// `maxHeight`, or, when that edge would fall between the top of a section's header and the bottom of the section's
    /// first row, the top of that header: the section then waits under the fold, reachable by scrolling, and shows
    /// its header and first row together. `rowCounts` are the sections' row counts in list order.
    static func height(fitting maxHeight: CGFloat, rowCounts: [Int], scale: UIScale) -> CGFloat {
        let header = scale.length(Layout.searchEverywhereSectionHeaderHeight)
        let row = scale.length(Layout.quickOpenRowHeight)
        var top = scale.length(Layout.popupRowInset)
        for count in rowCounts where count > 0 {
            if maxHeight > top, maxHeight < top + header + row {
                return top
            }
            top += header + row * CGFloat(count)
        }
        return maxHeight
    }
}
