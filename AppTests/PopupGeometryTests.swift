import CoreGraphics
@testable import Kite
import Testing

/// The popup family's shared geometry (step 31 fix round 1): the card narrows in a narrow window, the list shrinks to
/// the room a low window leaves, so the field and the footer fit at every text size.
struct PopupGeometryTests {
    /// 80 (top inset) + 16 (bottom margin) + 50 + 34 + 2 of chrome under 380 of content: lower than the real minimum,
    /// whose hosted content view is 640 × 460 (832 × 586 at Extra Large), `Layout.windowMinHeight` under the title-bar
    /// row.
    private static let minimumContentMedium: CGFloat = 380

    @Test func aRoomyWindowGetsTheFullCard() {
        #expect(PopupGeometry.cardWidth(windowWidth: 1200, scale: .medium) == 640)
        #expect(PopupGeometry.cardWidth(windowWidth: 1200, scale: UITextSize.extraLarge.scale) == 832)
        #expect(PopupGeometry.listBudget(scale: .medium) == 376)
        let fixed = PopupGeometry.fixedHeight(scale: .medium)
        #expect(fixed == 86)
        #expect(PopupGeometry.listMaxHeight(contentHeight: 900, fixedHeight: fixed, scale: .medium) == 376)
    }

    /// The one rule, for a top that is not Quick Open's; never negative.
    @Test func theRoomUnderAnyCardsTopKeepsTheBottomMargin() {
        #expect(PopupGeometry.room(contentHeight: 460, top: 96) == 348)
        #expect(PopupGeometry.room(contentHeight: 460, top: 96, fixedHeight: 80) == 268)
        #expect(PopupGeometry.room(contentHeight: 100, top: 96) == 0)
        #expect(PopupGeometry.fixedHeight(scale: .medium, field: Layout.branchPopupFieldHeight) == 80)
    }

    /// What is not the list keeps its measured height; the list takes the rest, up to its budget.
    @Test func theListGetsWhatTheCardsOtherPartsLeave() {
        let fit = PopupCardFit(content: 300, list: 240)
        #expect(fit.listMaxHeight(room: 200) == 140)
        #expect(fit.listMaxHeight(room: 400, budget: 240) == 240)
        #expect(fit.listMaxHeight(room: 40) == 0, "never negative")
        #expect(PopupCardFit().listMaxHeight(room: 200) == 200, "nothing measured yet")
    }

    @Test func theMinimumWindowNarrowsTheCardByTheMarginOnEachSide() {
        #expect(Layout.popupHorizontalWindowMargin == 16)
        #expect(PopupGeometry.cardWidth(windowWidth: 640, scale: .medium) == 608)
        #expect(PopupGeometry.cardWidth(windowWidth: 832, scale: UITextSize.extraLarge.scale) == 800)
        #expect(PopupGeometry.cardWidth(windowWidth: 20, scale: .medium) == 0, "never negative")
    }

    @Test func theMinimumWindowShrinksTheList() {
        let plain = PopupGeometry.fixedHeight(scale: .medium)
        let content = Self.minimumContentMedium
        #expect(PopupGeometry.listMaxHeight(contentHeight: content, fixedHeight: plain, scale: .medium) == 198)
        let tabBar = scaleLength(Layout.searchEverywhereTabBarHeight) + Layout.hairlineWidth
        let searchEverywhere = PopupGeometry.fixedHeight(scale: .medium, extra: tabBar)
        #expect(PopupGeometry.listMaxHeight(contentHeight: content, fixedHeight: searchEverywhere, scale: .medium)
            == 167)
        #expect(PopupGeometry.listMaxHeight(contentHeight: 10, fixedHeight: plain, scale: .medium) == 0)
    }

    /// At every text size, with and without Search Everywhere's tab bar, the whole card (field, list, footer) sits
    /// between the top inset and the bottom margin of the minimum window.
    @Test(arguments: UITextSize.allCases, [false, true])
    func theCardAlwaysFitsTheMinimumWindow(size: UITextSize, hasTabBar: Bool) {
        let scale = size.scale
        let content = scale.length(Layout.windowMinHeight) - Layout.titlebarRowHeight
        let extra = hasTabBar ? scale.length(Layout.searchEverywhereTabBarHeight) + Layout.hairlineWidth : 0
        let fixed = PopupGeometry.fixedHeight(scale: scale, extra: extra)
        let list = PopupGeometry.listMaxHeight(contentHeight: content, fixedHeight: fixed, scale: scale)
        #expect(list >= scale.length(Layout.quickOpenRowHeight) * 3, "\(size): at least three rows show")
        #expect(Layout.quickOpenTopInset + fixed + list + Layout.findPopupVerticalWindowMargin <= content)
        // Since UX2-01 (720 pt) the minimum window holds the whole card at Medium and Small; it narrows only above.
        let width = PopupGeometry.cardWidth(windowWidth: scale.length(Layout.windowMinWidth), scale: scale)
        let room = scale.length(Layout.windowMinWidth) - 2 * Layout.popupHorizontalWindowMargin
        #expect(width == min(scale.length(Layout.quickOpenWidth), room))
    }

    private func scaleLength(_ length: ScalableLength) -> CGFloat {
        UIScale.medium.length(length)
    }
}
