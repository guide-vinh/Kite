import CoreGraphics

/// The Find in Files popup's card size for a window content size. Pure.
///
/// The card takes `Layout.findPopupWidthFraction` × `Layout.findPopupHeightFraction` of the window, at least
/// `Layout.findPopupMinWidth` × `Layout.findPopupMinHeight`, and never more than the window less
/// `Layout.findPopupWindowMargin` on each side (so it fits the smallest window, `Layout.windowMinWidth` ×
/// `Layout.windowMinHeight`).
enum FindPopupGeometry {
    static func cardSize(in window: CGSize) -> CGSize {
        CGSize(
            width: dimension(
                window.width, fraction: Layout.findPopupWidthFraction, minimum: Layout.findPopupMinWidth
            ),
            height: dimension(
                window.height, fraction: Layout.findPopupHeightFraction, minimum: Layout.findPopupMinHeight
            )
        )
    }

    private static func dimension(_ available: CGFloat, fraction: CGFloat, minimum: CGFloat) -> CGFloat {
        let room = max(0, available - 2 * Layout.findPopupWindowMargin)
        return min(max((available * fraction).rounded(), minimum), room)
    }
}
