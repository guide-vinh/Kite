import AppKit
@testable import TerminalKit

/// Draws real terminal views into a window capture from captures of their own (step 22 fix round B1, brief 49 fix
/// round 2, R1): the views passed as `terminalViews` are hidden while the window draws (`hide` / `show`) and then
/// drawn over their place, as the screen composites their layers. A Kite grid (`TerminalGridView`) is drawn through
/// its own `draw(_:)` (`TerminalGridCapture`): `cacheDisplay` cannot read its layer's IOSurface.
@MainActor
enum TerminalViewCapture {
    /// Hides each visible view of `views`; returns those it hid.
    static func hide(_ views: [NSView]) -> [NSView] {
        let visible = views.filter { !$0.isHidden }
        visible.forEach { $0.isHidden = true }
        return visible
    }

    /// Shows `views` again (after `hide`); showing a shown view does nothing.
    static func show(_ views: [NSView]) {
        views.forEach { $0.isHidden = false }
    }

    /// `capture` with each visible view of `views` captured alone, flattened onto its layer's background color, and
    /// drawn over the view's place.
    static func overlay(_ views: [NSView], on capture: NSBitmapImageRep, frameView: NSView) -> NSBitmapImageRep? {
        guard let image = capture.cgImage, let context = makeContext(width: image.width, height: image.height) else {
            return nil
        }
        let scale = CGFloat(image.width) / frameView.bounds.width
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        for view in views where view.window === frameView.window && !view.isHiddenOrHasHiddenAncestor {
            draw(view, into: context, scale: scale, frameView: frameView)
            // Subviews outside the view's bounds were hidden with it during the window's pass (`hide`): each is drawn
            // on its own as well.
            for subview in view.subviews where !subview.isHidden && !view.bounds.contains(subview.frame) {
                draw(subview, into: context, scale: scale, frameView: frameView)
            }
        }
        return context.makeImage().map(NSBitmapImageRep.init(cgImage:))
    }

    /// `view` captured alone and drawn over its place in `context` (a capture of `frameView` at `scale`).
    private static func draw(_ view: NSView, into context: CGContext, scale: CGFloat, frameView: NSView) {
        guard let alone = captureAlone(view)?.cgImage else {
            return
        }
        let rect = frameView.convert(view.bounds, from: view)
        let flippedY = frameView.isFlipped ? frameView.bounds.height - rect.maxY : rect.minY
        context.draw(alone, in: CGRect(
            x: rect.minX * scale, y: flippedY * scale, width: rect.width * scale, height: rect.height * scale
        ))
    }

    /// The view drawn on its own, flattened onto its layer's background color when it has one; a Kite grid (or a view
    /// holding one) through the grid's own `draw(_:)` (`TerminalGridCapture`).
    static func captureAlone(_ view: NSView) -> NSBitmapImageRep? {
        if let grid = view as? TerminalGridView {
            // try?: a grid that cannot be drawn (no size) gives no capture, the same as `nil` below.
            return try? TerminalGridCapture.drawDirectly(grid)
        }
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return nil
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let grids = TerminalGridCapture.gridViews(under: view)
        // try?: a grid that cannot be drawn leaves the plain capture, which still shows everything around it.
        let overlaid = grids.isEmpty ? nil : try? TerminalGridCapture.overlay(grids, on: bitmap, frameView: view)
        let drawn = overlaid ?? bitmap
        guard let background = view.layer?.backgroundColor else {
            return drawn
        }
        return SnapshotRenderer.flatten(drawn, onto: background)
    }

    private static func makeContext(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }
}
