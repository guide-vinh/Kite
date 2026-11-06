import CoreGraphics

/// How tall the project quick switcher's list may be. Pure.
enum ProjectSwitcherGeometry {
    /// Quick Open's list budget, or less when the window has less room: the field and the footer always stay inside the
    /// window, `Layout.findPopupVerticalWindowMargin` above its bottom edge, at every text size. `contentHeight` is the
    /// height of the content below the title-bar row, which the card's top inset is measured from.
    static func listMaxHeight(contentHeight: CGFloat, scale: UIScale) -> CGFloat {
        let budget = scale.length(Layout.quickOpenRowHeight) * Layout.quickOpenVisibleRows
            + 2 * scale.length(Layout.popupRowInset)
        let chrome = Layout.quickOpenTopInset + Layout.findPopupVerticalWindowMargin
            + scale.length(Layout.quickOpenFieldHeight) + scale.length(Layout.popupFooterHeight)
            + 2 * Layout.hairlineWidth
        return max(0, min(budget, contentHeight - chrome))
    }
}
