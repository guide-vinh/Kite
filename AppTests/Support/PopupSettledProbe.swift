import AppKit
@testable import Kite

/// Whether the popup lists in a window have finished their appear animation (each list's
/// `PopupScrollOriginSnapView` has run, which it does after the card's animation), and where a Find in Files list is.
@MainActor
enum PopupSettledProbe {
    /// `true` when no list under `root` is still waiting (also when there is no popup list).
    static func isSettled(under root: NSView) -> Bool {
        if let snap = root as? PopupScrollOriginSnapView, !snap.hasSnapped {
            return false
        }
        return root.subviews.allSatisfy(isSettled(under:))
    }

    /// `true` when a popup list has appeared under `root`.
    static func hasCard(under root: NSView) -> Bool {
        root is PopupScrollOriginSnapView || root.subviews.contains(where: hasCard(under:))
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
