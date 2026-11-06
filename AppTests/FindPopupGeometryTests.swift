import CoreGraphics
@testable import Kite
import Testing

/// The Find in Files popup's card size: 840 wide unless the window keeps less than 80 pt on a side (round 3); a share
/// of the window's height with a minimum, never past the window's top and bottom margins; never negative.
struct FindPopupGeometryTests {
    @Test func theWidthTokensAre840And80() {
        #expect(Layout.findPopupWidth.base == 840)
        #expect(Layout.findPopupWindowMargin == 80)
    }

    @Test func aWideWindowGets840() {
        #expect(FindPopupGeometry.cardSize(in: CGSize(width: 1400, height: 900)).width == 840)
        #expect(FindPopupGeometry.cardSize(in: CGSize(width: 2560, height: 1400)).width == 840)
        // Exactly 840 + 2 × 80: still the full width.
        #expect(FindPopupGeometry.cardSize(in: CGSize(width: 1000, height: 900)).width == 840)
    }

    @Test func aNarrowWindowKeeps80OnEachSide() {
        let minimum = FindPopupGeometry.cardSize(in: CGSize(width: Layout.windowMinWidth.base, height: 900))
        #expect(minimum.width == Layout.windowMinWidth.base - 160)
        #expect(FindPopupGeometry.cardSize(in: CGSize(width: 900, height: 900)).width == 740)
    }

    @Test func theWidthIsNeverNegative() {
        #expect(FindPopupGeometry.cardSize(in: CGSize(width: 100, height: 900)).width == 0)
        #expect(FindPopupGeometry.cardSize(in: .zero) == .zero)
    }

    @Test func theHeightIsSeventyPercentOfATypicalWindow() {
        #expect(FindPopupGeometry.cardSize(in: CGSize(width: 1400, height: 900)).height == 630)
    }

    @Test func aLowWindowGetsTheMinimumHeightInsideItsMargins() {
        let height = FindPopupGeometry.cardSize(in: CGSize(width: 1400, height: Layout.windowMinHeight.base)).height
        #expect(height == Layout.findPopupMinHeight.base)
        #expect(height <= Layout.windowMinHeight.base - 2 * Layout.findPopupVerticalWindowMargin)
        let tiny = FindPopupGeometry.cardSize(in: CGSize(width: 1400, height: 300)).height
        #expect(tiny == 300 - 2 * Layout.findPopupVerticalWindowMargin)
    }
}
