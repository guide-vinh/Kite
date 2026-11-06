import CoreGraphics

/// Where a level-3 popup card of Quick Open's family (Search Everywhere, Quick Open, Recent Files, Go to Line, the
/// project switcher) fits in its window at a UI text size. Pure.
///
/// Width: `Layout.quickOpenWidth` (scaled), or less when the window is narrower than that plus
/// `Layout.popupHorizontalWindowMargin` on each side. List height: Quick Open's budget (`Layout.quickOpenVisibleRows`
/// rows plus the inset above and below), or less when the window leaves less room under the card's top
/// (`Layout.quickOpenTopInset`) for the card's fixed parts and `Layout.findPopupVerticalWindowMargin` above the
/// window's bottom edge, so the field and the footer stay inside the window at every text size. The window margins
/// do not scale. Nothing is ever negative.
enum PopupGeometry {
    static func cardWidth(windowWidth: CGFloat, scale: UIScale) -> CGFloat {
        max(0, min(scale.length(Layout.quickOpenWidth), windowWidth - 2 * Layout.popupHorizontalWindowMargin))
    }

    /// `Layout.quickOpenVisibleRows` rows plus the list's inset above and below.
    static func listBudget(scale: UIScale) -> CGFloat {
        scale.length(Layout.quickOpenRowHeight) * Layout.quickOpenVisibleRows + 2 * scale.length(Layout.popupRowInset)
    }

    /// The height of a list card's parts around its list: the field row and the footer, each with its hairline, plus
    /// `extra` (Search Everywhere's tab bar with its divider, and a status line when one shows).
    static func fixedHeight(scale: UIScale, extra: CGFloat = 0) -> CGFloat {
        scale.length(Layout.quickOpenFieldHeight) + scale.length(Layout.popupFooterHeight) + 2 * Layout.hairlineWidth
            + extra
    }

    /// How tall a card's list may be in a window whose content below the title-bar row is `contentHeight` tall: the
    /// budget, or the room left under the card's top for `fixedHeight` and the bottom margin.
    static func listMaxHeight(contentHeight: CGFloat, fixedHeight: CGFloat, scale: UIScale) -> CGFloat {
        let room = contentHeight - Layout.quickOpenTopInset - Layout.findPopupVerticalWindowMargin - fixedHeight
        return max(0, min(listBudget(scale: scale), room))
    }
}
