import CoreGraphics

/// Where the branch popup sits (git spec §2): under the branch button (x = button x, y = button bottom + gap), or at
/// the window's leading content inset at the same height while the sidebar is hidden; its preferred width, never wider
/// than the window minus a margin each side, and pulled in so it stays in the window. Pure.
struct BranchPopupGeometry: Sendable, Equatable {
    /// The window's content size.
    let window: CGSize
    /// Space kept each side when sizing the card (spec: 80).
    let windowMargin: CGFloat
    /// Space kept between the card and the window's leading and trailing edges.
    let edgeMargin: CGFloat
    /// Space between the button and the card (spec: 8).
    let buttonGap: CGFloat
    /// Where the card goes without a button.
    let fallbackOrigin: CGPoint

    /// The card for a button at `button` (window coordinates from the top; `nil`: the sidebar is hidden).
    func placement(button: CGRect?, preferredWidth: CGFloat) -> PopupCardPlacement {
        let width = min(preferredWidth, window.width - 2 * windowMargin)
        let origin = button.map { CGPoint(x: $0.minX, y: $0.maxY + buttonGap) } ?? fallbackOrigin
        let x = max(min(origin.x, window.width - width - edgeMargin), edgeMargin)
        return PopupCardPlacement(
            origin: CGPoint(x: x, y: origin.y),
            width: width,
            maxHeight: PopupGeometry.room(contentHeight: window.height, top: origin.y)
        )
    }
}
