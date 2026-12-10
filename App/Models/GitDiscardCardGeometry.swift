import CoreGraphics

/// Where the discard card sits: centred in the window, at Quick Open's height, never wider than the window's margins.
struct GitDiscardCardGeometry: Sendable, Equatable {
    let window: CGSize
    let preferredWidth: CGFloat
    let top: CGFloat
    let edgeMargin: CGFloat

    var placement: PopupCardPlacement {
        let width = min(preferredWidth, window.width - 2 * edgeMargin)
        return PopupCardPlacement(
            origin: CGPoint(x: (window.width - width) / 2, y: top),
            width: width,
            maxHeight: PopupGeometry.room(contentHeight: window.height, top: top)
        )
    }
}
