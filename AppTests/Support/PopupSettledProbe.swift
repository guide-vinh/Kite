import AppKit
@testable import Kite

/// Whether the popup cards in a window have finished their appear animation, and where a Find in Files list is.
@MainActor
enum PopupSettledProbe {
    /// `true` when no card under `root` is still appearing (also when there is no card).
    static func isSettled(under root: NSView) -> Bool {
        if let marker = root as? PopupSettledMarkerView, !marker.hasSettled {
            return false
        }
        return root.subviews.allSatisfy(isSettled(under:))
    }

    /// `true` while a layer under `root` still has a transform that is not affine: a popup card's appear scale
    /// (`PopupCardScaleEffect`) before it is the identity. `cacheDisplay` (`CALayer.render(in:)`) does not apply such a
    /// transform, so it draws the card's text, plates and buttons at the card's own coordinates from the window's
    /// top-left corner (brief V1a: `discard-many-fern-medium-dark`, and step 30's cause H). The window server applies
    /// it, so this is a state of the capture, not of the window. One full render run captured the card after
    /// `isSettled` with the transform still on (why SwiftUI ended in that order is not known), so the render waits for
    /// both.
    static func hasProjectedLayer(under root: NSView) -> Bool {
        root.layer.map(hasProjectedLayer(in:)) ?? false
    }

    private static func hasProjectedLayer(in layer: CALayer) -> Bool {
        !CATransform3DIsAffine(layer.transform) || (layer.sublayers ?? []).contains(where: hasProjectedLayer(in:))
    }

    /// `true` when a card has appeared under `root`.
    static func hasCard(under root: NSView) -> Bool {
        root is PopupSettledMarkerView || root.subviews.contains(where: hasCard(under:))
    }

    /// The `NSClipView` of the Find in Files results under `root`: the only list with the fades' content margin.
    static func findListClip(under root: NSView) -> NSClipView? {
        let fadeHeight = Layout.findPopupResultsFadeHeight.base
        if let scrollView = root as? NSScrollView, scrollView.contentInsets.top == fadeHeight {
            return scrollView.contentView
        }
        return root.subviews.lazy.compactMap(findListClip(under:)).first
    }
}
