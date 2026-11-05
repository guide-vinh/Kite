import CoreGraphics
@testable import Kite
import Testing

/// The Find in Files popup's card size: a share of the window, a minimum, and never past the window's margins.
struct FindPopupGeometryTests {
    @Test func aTypicalWindowGetsSixtyBySeventyPercent() {
        let size = FindPopupGeometry.cardSize(in: CGSize(width: 1400, height: 900))
        #expect(size == CGSize(width: 840, height: 630))
    }

    @Test func aSmallWindowGetsTheMinimumThatStillFitsInsideItsMargins() {
        let window = CGSize(width: Layout.windowMinWidth, height: Layout.windowMinHeight)
        let size = FindPopupGeometry.cardSize(in: window)
        #expect(size == CGSize(width: Layout.findPopupMinWidth, height: Layout.findPopupMinHeight))
        #expect(size.width <= window.width - 2 * Layout.findPopupWindowMargin)
        #expect(size.height <= window.height - 2 * Layout.findPopupWindowMargin)
    }

    @Test func aWindowSmallerThanTheMinimumKeepsItsMargins() {
        let size = FindPopupGeometry.cardSize(in: CGSize(width: 400, height: 300))
        let margins = 2 * Layout.findPopupWindowMargin
        #expect(size == CGSize(width: 400 - margins, height: 300 - margins))
        #expect(FindPopupGeometry.cardSize(in: .zero) == .zero)
    }
}
