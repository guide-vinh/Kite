import AppKit
@testable import Kite
import QuartzCore
import SwiftUI
import Testing

/// The render harness waits while a layer still has a transform that is not affine (`PopupSettledProbe`, brief V1a):
/// `cacheDisplay` would draw that layer's content at the wrong place.
@MainActor
struct PopupProjectedLayerTests {
    private func tree() -> (root: NSView, inner: CALayer) {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        root.layer = CALayer()
        root.wantsLayer = true
        let middle = CALayer()
        root.layer?.addSublayer(middle)
        let inner = CALayer()
        middle.addSublayer(inner)
        return (root, inner)
    }

    @Test func aTreeOfAffineLayersIsNotProjected() {
        let (root, inner) = tree()
        inner.transform = CATransform3DMakeScale(0.98, 0.98, 1)
        #expect(!PopupSettledProbe.hasProjectedLayer(under: root))
    }

    /// A scale with a perspective term, as the card's appear scale has.
    @Test func aNestedProjectionIsFound() {
        let (root, inner) = tree()
        var transform = CATransform3DMakeScale(0.98, 0.98, 1)
        transform.m34 = -1.0 / 500
        inner.transform = transform
        #expect(PopupSettledProbe.hasProjectedLayer(under: root))
    }

    /// A real popup card: projected while it appears, not once it settled.
    @Test func aRealCardIsProjectedOnlyWhileItAppears() async throws {
        let card = QuickOpenCard(accessibilityLabel: "", dismiss: {}) {
            Text(verbatim: "card")
        }
        let window = HostingWindowFactory.makeWindow(
            with: card, size: NSSize(width: 800, height: 400), appearsKey: true
        )
        defer { window.close() }
        let frameView = try #require(window.contentView?.superview)
        #expect(await Poll.until { PopupSettledProbe.hasProjectedLayer(under: frameView) })
        #expect(await Poll.until {
            PopupSettledProbe.isSettled(under: frameView) && !PopupSettledProbe.hasProjectedLayer(under: frameView)
        })
    }
}
