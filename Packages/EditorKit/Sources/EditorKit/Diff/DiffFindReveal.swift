import CoreGraphics

/// Where a column must scroll so a find match is on screen: clear of the find bar and, on a row cut at the trailing
/// edge, clear of that row's fade (git spec, Diff section). Pure.
enum DiffFindReveal {
    struct Viewport: Equatable {
        /// The scroll origin (x from the content's leading edge).
        var origin: CGPoint
        var width: CGFloat
        var height: CGFloat
        /// How much of the top a find bar covers.
        var topInset: CGFloat
    }

    /// The origin showing `rect`; the current one when it already shows. `lineEnd` is where the match's row ends.
    static func origin(
        revealing rect: CGRect, lineEnd: CGFloat, in viewport: Viewport, fadeWidth: CGFloat
    ) -> CGPoint {
        CGPoint(
            x: x(revealing: rect, lineEnd: lineEnd, in: viewport, fadeWidth: fadeWidth),
            y: y(revealing: rect, in: viewport)
        )
    }

    private static func y(revealing rect: CGRect, in viewport: Viewport) -> CGFloat {
        if rect.minY < viewport.origin.y + viewport.topInset {
            return rect.minY - viewport.topInset
        }
        if rect.maxY > viewport.origin.y + viewport.height {
            return rect.maxY - viewport.height
        }
        return viewport.origin.y
    }

    /// A row that fits has no fade. A cut row needs the fade's width past the match, or only its own end. A match
    /// wider than the pane keeps its start in view.
    private static func x(
        revealing rect: CGRect, lineEnd: CGFloat, in viewport: Viewport, fadeWidth: CGFloat
    ) -> CGFloat {
        let edge = viewport.origin.x + viewport.width
        let needed = lineEnd > edge ? min(rect.maxX + fadeWidth, lineEnd) : rect.maxX
        let x = needed > edge ? needed - viewport.width : viewport.origin.x
        return min(x, rect.minX)
    }
}
