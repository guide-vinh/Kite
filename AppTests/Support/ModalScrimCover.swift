import AppKit
@testable import Kite

/// Tells whether a text sits under the dimmed scrim of the frontmost popup card (POL1, ADR 2026-11-24): every popup
/// card (`QuickOpenCard`: the switcher, Search Everywhere, Quick Open, the branch popup, …) dims the whole window
/// content with its scrim, and the text below it is not readable content by design, so its contrast is not judged.
///
/// `CoveredTextProbe` cannot see this for SwiftUI text: the hosting view that draws the text also draws the scrim and
/// the card. So the scrim is found by its click catcher (`QuickOpenScrimView`, which keeps the card's frame and the
/// undimmed cutout): only the frontmost one counts (the last one in the view tree, drawn above the others), and only
/// while its card is presented (`behavior.isActive`, so not during the fade-out). Text inside the card's frame, or on
/// the cutout (the branch button), is above the scrim or undimmed: still judged. Without such a scrim nothing is
/// covered.
@MainActor
struct ModalScrimCover {
    /// The frontmost scrim, in window coordinates (points from the window frame's top-left corner, y down).
    struct Geometry: Equatable {
        let scrim: CGRect
        let card: CGRect?
        let cutout: CGRect?
    }

    let frontmost: Geometry?

    init(window: NSWindow) {
        frontmost = Self.frontmostScrim(in: window)
    }

    init(frontmost: Geometry?) {
        self.frontmost = frontmost
    }

    /// `element` lies under the frontmost scrim, outside its card and its cutout.
    func covers(_ element: LayoutElement) -> Bool {
        guard let frontmost else {
            return false
        }
        return Self.isUnderScrim(LayoutChecks.shownFrame(of: element), frontmost)
    }

    /// A frame the scrim reaches, not wholly inside the card (whose texts lie within it) and not on the cutout.
    static func isUnderScrim(_ frame: CGRect, _ geometry: Geometry) -> Bool {
        guard !frame.isEmpty, geometry.scrim.intersects(frame) else {
            return false
        }
        let tolerance = LayoutAuditLimits.outsideTolerance
        if let card = geometry.card, card.insetBy(dx: -tolerance, dy: -tolerance).contains(frame) {
            return false
        }
        if let cutout = geometry.cutout, cutout.intersects(frame) {
            return false
        }
        return true
    }

    /// The last active scrim of `window`'s content view tree (depth first: a later subview is drawn above).
    private static func frontmostScrim(in window: NSWindow) -> Geometry? {
        guard let content = window.contentView else {
            return nil
        }
        var scrims: [QuickOpenScrimView] = []
        collect(from: content, into: &scrims)
        guard let scrim = scrims.last(where: { $0.behavior.isActive() }) else {
            return nil
        }
        let origin = LayoutAudit.contentRect(of: window).origin
        let place = { (rect: CGRect) in rect.offsetBy(dx: origin.x, dy: origin.y) }
        let frame = scrim.convert(scrim.bounds, to: nil)
        return Geometry(
            scrim: CGRect(x: frame.minX, y: window.frame.height - frame.maxY, width: frame.width, height: frame.height),
            card: scrim.cardFrame?.frame.map(place),
            cutout: scrim.cutout.map(place)
        )
    }

    private static func collect(from view: NSView, into scrims: inout [QuickOpenScrimView]) {
        guard !view.isHidden, view.alphaValue > 0 else {
            return
        }
        if let scrim = view as? QuickOpenScrimView {
            scrims.append(scrim)
        }
        for subview in view.subviews {
            collect(from: subview, into: &scrims)
        }
    }
}
