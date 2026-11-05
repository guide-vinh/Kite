import CoreGraphics

/// The Find in Files popup's card size for a window content size. Pure.
///
/// Width (round 3): `Layout.findPopupWidth` (840), never more than the window less `Layout.findPopupWindowMargin` (80)
/// on each side. Height: `Layout.findPopupHeightFraction` of the window, at least `Layout.findPopupMinHeight`, and
/// never
/// more than the window less `Layout.findPopupVerticalWindowMargin` above and below (so it fits the smallest window,
/// `Layout.windowMinWidth` × `Layout.windowMinHeight`). Neither is ever negative.
enum FindPopupGeometry {
    static func cardSize(in window: CGSize) -> CGSize {
        CGSize(width: width(in: window.width), height: height(in: window.height))
    }

    private static func width(in available: CGFloat) -> CGFloat {
        max(0, min(Layout.findPopupWidth, available - 2 * Layout.findPopupWindowMargin))
    }

    private static func height(in available: CGFloat) -> CGFloat {
        let room = max(0, available - 2 * Layout.findPopupVerticalWindowMargin)
        return min(max((available * Layout.findPopupHeightFraction).rounded(), Layout.findPopupMinHeight), room)
    }
}
