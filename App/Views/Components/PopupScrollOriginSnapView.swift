import AppKit

/// The card's scale animation leaves a sub-pixel origin in the list's `NSClipView` (a few hundredths of a point,
/// different at each opening) and nothing resets it, so the rows' edges stay antialiased differently from one opening
/// to the next. This view, inside the scroll content, puts the clip back on the pixel grid, once.
///
/// Why it exists instead of removing the cause: SwiftUI hands an affine scale to AppKit-backed views as their own
/// geometry. A non-affine scale stops that and makes this view unnecessary, but the query field's text then renders as
/// selected, a Medium change. `.visualEffect`, `.geometryGroup()` on the card, an affine `GeometryEffect`
/// with `.ignoredByLayout()` and snapping inside `updateNSView` all failed.
final class PopupScrollOriginSnapView: NSView {
    /// The snap has run (it has nothing to do when the list came after the animation).
    private(set) var hasSnapped = false

    func snapOnce() {
        guard !hasSnapped else {
            return
        }
        hasSnapped = true
        guard let scrollView = enclosingScrollView, let window else {
            return
        }
        let clip = scrollView.contentView
        let origin = clip.bounds.origin
        let backing = window.convertPointToBacking(origin)
        let snapped = window.convertPointFromBacking(NSPoint(x: backing.x.rounded(), y: backing.y.rounded()))
        if snapped != origin {
            clip.scroll(to: snapped)
            scrollView.reflectScrolledClipView(clip)
        }
    }
}
