import QuartzCore
import SwiftUI

/// The popup card's appear scale, about its centre, kept out of the AppKit views' geometry.
///
/// `.scaleEffect` is affine, and SwiftUI passes an affine scale down to the AppKit-backed views inside (the lists, the
/// text fields) as their own geometry: while it runs, they measure at size / scale, a list's `NSClipView` keeps a
/// sub-pixel origin afterwards, and a `ScrollViewProxy.scrollTo` jumps. A transform that is not affine cannot go that
/// way, so SwiftUI applies it to the layer and the views keep their real sizes. `.ignoredByLayout()` and an affine
/// `GeometryEffect` do not help.
struct PopupCardScaleEffect: GeometryEffect {
    /// `m14`, the perspective per point of x. It draws nothing: a point 1000 pt from the card's left edge moves by a
    /// thousandth of a point. It is here only because a transform with it is not affine, which is what keeps the card's
    /// scale out of the AppKit views (see above). Without it, a selection made while the card appears jumps the list
    /// past its first group and the rows' edges antialias differently at each opening. It relies on how SwiftUI treats
    /// a projection, which is not API: `PopupListSettleTests.aSelectionThatFitsLeavesTheListAtRest` and
    /// `.aScaledCardLeavesItsAppKitViewsAtTheirOwnSize` fail if a later macOS stops honouring it.
    private static let nonAffineTerm: CGFloat = 1e-9

    var scale: CGFloat

    var animatableData: CGFloat {
        get { scale }
        set { scale = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        guard scale != 1 else {
            return ProjectionTransform()
        }
        var transform = CATransform3DMakeTranslation(size.width / 2, size.height / 2, 0)
        transform = CATransform3DScale(transform, scale, scale, 1)
        transform = CATransform3DTranslate(transform, -size.width / 2, -size.height / 2, 0)
        transform.m14 = Self.nonAffineTerm
        return ProjectionTransform(transform)
    }
}
