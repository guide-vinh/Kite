import CoreGraphics

/// Where a mouse-down goes while a popup card's scrim is in the window (UX1-05, UX1-06); points and frames from the
/// window content's top-leading corner.
enum PopupScrimClickRoute: Sendable, Equatable {
    /// Not the scrim's: the card was dismissed and is fading out (UX1-06), or the point is on the card.
    case ignored
    /// The scrim takes the click and closes the card; nothing under it gets the click (a modal card; in the title-bar
    /// row, so a click there is never a window drag, zoom or tab click, `QuickOpenTopRowHitTests`; on the cutout, the
    /// branch button, whose own click would open the popup again).
    case closes
    /// The card closes and the same click goes on to the view under it.
    case closesAndPassesThrough

    /// The route of a mouse-down at `point`: `card` is the card's frame (`nil` until it is known), `cutout` the
    /// undimmed area, `titleRowHeight` the height of the title-bar row at the top of the window.
    static func route(
        at point: CGPoint,
        outsideClick: PopupOutsideClick,
        isActive: Bool,
        card: CGRect?,
        cutout: CGRect?,
        titleRowHeight: CGFloat
    ) -> Self {
        guard isActive else {
            return .ignored
        }
        // Until the card has reported its frame (its first frames on screen), a click is treated as modal: the card,
        // above the scrim, still gets its own clicks, and no click on it can close it.
        guard outsideClick == .closesAndPassesThrough, let card else {
            return .closes
        }
        if card.contains(point) {
            return .ignored
        }
        if point.y < titleRowHeight || cutout?.contains(point) == true {
            return .closes
        }
        return .closesAndPassesThrough
    }
}
