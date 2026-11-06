import CoreGraphics

/// Whether the failure output has more text below what shows, and so how tall the fade at its bottom is. The scroller
/// holds the sentence and the box, so the fade only covers what shows of the box. Pure.
struct CommitOutputFade: Sendable, Equatable {
    /// The scroller's height.
    var viewport: CGFloat = 0
    /// The box's top and bottom, from the scroller's top.
    var boxTop: CGFloat = 0
    var boxBottom: CGFloat = 0

    /// The fade's height, `limit` at most; 0 when everything fits or the box is scrolled to its end. `slack` is how far
    /// from the end counts as the end.
    func height(limit: CGFloat, slack: CGFloat) -> CGFloat {
        guard boxBottom - viewport > slack else { return 0 }
        return max(0, min(limit, viewport - boxTop))
    }
}
