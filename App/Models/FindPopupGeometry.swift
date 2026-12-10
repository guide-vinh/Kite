import CoreGraphics

/// The Find in Files popup's card size for a window content size at a UI text size. Pure.
///
/// Width (round 3): `Layout.findPopupWidth` (Medium 840, scaled), never more than the window less
/// `Layout.findPopupWindowMargin` (80) on each side. Height: `Layout.findPopupHeightFraction` of the window, at least
/// `Layout.findPopupMinHeight` (scaled), and never more than the window less `Layout.findPopupVerticalWindowMargin`
/// above and below (so it fits the smallest window, `Layout.windowMinWidth` × `Layout.windowMinHeight`). The window
/// margins do not scale. Neither size is ever negative.
enum FindPopupGeometry {
    static func cardSize(in window: CGSize, scale: UIScale = .medium) -> CGSize {
        CGSize(width: width(in: window.width, scale: scale), height: height(in: window.height, scale: scale))
    }

    private static func width(in available: CGFloat, scale: UIScale) -> CGFloat {
        max(0, min(scale.length(Layout.findPopupWidth), available - 2 * Layout.findPopupWindowMargin))
    }

    private static func height(in available: CGFloat, scale: UIScale) -> CGFloat {
        let room = max(0, available - 2 * Layout.findPopupVerticalWindowMargin)
        let wanted = max(
            (available * Layout.findPopupHeightFraction).rounded(),
            scale.length(Layout.findPopupMinHeight)
        )
        return min(wanted, room)
    }
}
