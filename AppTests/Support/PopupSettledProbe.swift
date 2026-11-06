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
