import AppKit

/// Scroll origins measured from the leading edge of the text, and programmatic scrolling that stays in range.
///
/// The line-number gutter is an overlaid ruler: the clip view runs under it with a leading content inset, so its
/// leftmost bounds origin is `-contentInsets.left`, not 0, and that inset only exists once the scroll view has laid
/// out. A raw origin stored before that (x = 0) and replayed after it (`scroll(to:)` does not constrain) put the text's
/// first columns under the gutter (brief 27 Piece C-F1). Stored origins are therefore leading-edge based: x = 0 is the
/// text's leading edge whatever the inset was when they were taken.
extension NSClipView {
    /// The bounds origin with the leading content inset added back: x = 0 at the text's leading edge.
    var leadingOrigin: NSPoint {
        NSPoint(x: bounds.origin.x + contentInsets.left, y: bounds.origin.y)
    }

    /// Scrolls to a leading-edge based `point` (see `leadingOrigin`), its x constrained by `constrainBoundsRect` (the
    /// y is kept: callers lay the text out down to it first), then updates the scrollers.
    func scroll(toLeadingOrigin point: NSPoint) {
        let target = NSPoint(x: point.x - contentInsets.left, y: point.y)
        let allowed = constrainBoundsRect(NSRect(origin: target, size: bounds.size)).origin
        scroll(to: NSPoint(x: allowed.x, y: point.y))
        enclosingScrollView?.reflectScrolledClipView(self)
    }
}
