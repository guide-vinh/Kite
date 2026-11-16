import AppKit

/// Tells whether a text is covered by something drawn above it (RV1-P4 pattern 5): a popup card or its scrim over the
/// editor's empty state, a menu over a Settings row. The view that draws the text (`LayoutElementCollector`'s owner:
/// the label itself, or the hosting view of a SwiftUI text) is drawn alone, without its window; where that drawing is
/// opaque, the window's capture must show it, composited over whatever lies below. When at least
/// `LayoutAuditLimits.coveredTextMinimumShare` of those pixels differ, a view above it (a later sibling subtree, a
/// different hosting view, a window layer) drew over the text, and the text's contrast is that of the cover, not of the
/// text. Views below it and views that draw nothing (a click catcher, a frame probe) change no pixel, so they cover
/// nothing. A text drawn by the window's content view itself cannot be told apart from what covers it: never covered.
/// Each view is drawn once, and only for a text that failed the contrast check.
@MainActor
final class CoveredTextProbe {
    private let window: NSWindow
    private let capture: TextContrastSampler
    private let owners: [Int: NSView]
    private var drawings: [ObjectIdentifier: TextContrastSampler?] = [:]

    init(window: NSWindow, capture: TextContrastSampler, owners: [Int: NSView]) {
        self.window = window
        self.capture = capture
        self.owners = owners
    }

    /// Something drawn above `element`'s view changed most of the text's frame (the part on screen).
    func isCovered(_ element: LayoutElement) -> Bool {
        guard let owner = owners[element.id], owner !== window.contentView, let own = drawing(of: owner),
              let share = capture.changedShare(of: own, in: LayoutChecks.shownFrame(of: element))
        else {
            return false
        }
        return share >= LayoutAuditLimits.coveredTextMinimumShare
    }

    /// `view` drawn alone (its subviews included), placed at its frame in window coordinates.
    private func drawing(of view: NSView) -> TextContrastSampler? {
        let key = ObjectIdentifier(view)
        if let drawn = drawings[key] {
            return drawn
        }
        var drawn: TextContrastSampler?
        if !view.bounds.isEmpty, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let rect = view.convert(view.bounds, to: nil)
            let origin = CGPoint(x: rect.minX, y: window.frame.height - rect.maxY)
            drawn = TextContrastSampler(bitmap: bitmap, pointWidth: view.bounds.width, origin: origin)
        }
        drawings[key] = drawn
        return drawn
    }
}
