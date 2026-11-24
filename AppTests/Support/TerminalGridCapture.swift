import AppKit
@testable import TerminalKit
import Testing

/// Draws the Kite engine's grid (`TerminalGridView`) into test captures, which cannot read it otherwise.
///
/// On screen AppKit's display cycle calls the grid's `updateLayer()` (`TerminalGridView+Layer`), which hands the
/// layer an IOSurface; neither `cacheDisplay` nor `CALayer.render(in:)` reads those contents back, so a window
/// capture shows only the panel's background where the grid sits (the blank `p4-failure-kite-*` and Kite-engine demo
/// PNGs before TEMB Peer D). The grid's own `draw(_:)` takes the renderer's direct path instead (the same renderer,
/// rows, cursor, selection and overlays as the screen), so:
/// - `drawDirectly` draws one grid alone into a bitmap (the cursor renders);
/// - `overlay` draws every grid of a window capture over its place in it, as the window server composites it (the
///   failure-mark renders, the embed demo's PNGs).
///
/// Every render of a Kite-engine terminal goes through here, so the engine flip (G1) can reuse it for the panel
/// renders: capture the window as usual (`SnapshotRenderer.capture`), then `overlay(gridViews(under:), …)`.
/// Each draw first takes the frame still waiting (`renderNextFrame()`): output fed since the last display-link frame
/// (the demo's last prompt was missing from its PNG without it).
@MainActor
enum TerminalGridCapture {
    /// The scale of `drawDirectly`'s bitmap (a Retina capture).
    static let defaultScale: CGFloat = 2

    /// The grid's own `draw(_:)` into a new bitmap of its bounds at `scale`, flipped as the view is, in its effective
    /// appearance.
    static func drawDirectly(_ view: TerminalGridView, scale: CGFloat = defaultScale) throws -> NSBitmapImageRep {
        view.renderNextFrame() // The output fed since the last display-link frame (none waiting: nothing changes).
        let width = Int(view.bounds.width * scale), height = Int(view.bounds.height * scale)
        let context = try #require(makeContext(width: width, height: height))
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            view.draw(view.bounds)
        }
        NSGraphicsContext.restoreGraphicsState()
        return try NSBitmapImageRep(cgImage: #require(context.makeImage()))
    }

    /// Every grid view under `view` (`view` included).
    static func gridViews(under view: NSView) -> [TerminalGridView] {
        if let grid = view as? TerminalGridView {
            return [grid]
        }
        return view.subviews.flatMap(gridViews(under:))
    }

    /// `capture` (of `frameView`, at any scale) with each visible grid of `grids` drawn over its place
    /// (`drawDirectly`, at the capture's scale). The grids' own subviews (cursor overlay, find bar) are left as the
    /// window drew them.
    static func overlay(
        _ grids: [TerminalGridView], on capture: NSBitmapImageRep, frameView: NSView
    ) throws -> NSBitmapImageRep {
        let image = try #require(capture.cgImage)
        let context = try #require(makeContext(width: image.width, height: image.height))
        let scale = CGFloat(image.width) / frameView.bounds.width
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        for grid in grids where grid.window === frameView.window && !grid.isHiddenOrHasHiddenAncestor {
            let drawn = try #require(drawDirectly(grid, scale: scale).cgImage)
            draw(drawn, of: grid, into: context, scale: scale, frameView: frameView)
            // The grid's subviews (the blinking cursor's overlay in its "on" half, the find bar) over it again.
            for subview in grid.subviews where !subview.isHidden && subview.alphaValue > 0 {
                guard let bitmap = subview.bitmapImageRepForCachingDisplay(in: subview.bounds) else {
                    continue
                }
                subview.cacheDisplay(in: subview.bounds, to: bitmap)
                if let image = bitmap.cgImage {
                    draw(image, of: subview, into: context, scale: scale, frameView: frameView)
                }
            }
        }
        return try NSBitmapImageRep(cgImage: #require(context.makeImage()))
    }

    /// `image` (of `view`'s bounds) drawn over `view`'s place in `context`, a capture of `frameView` at `scale`.
    private static func draw(
        _ image: CGImage, of view: NSView, into context: CGContext, scale: CGFloat, frameView: NSView
    ) {
        let rect = frameView.convert(view.bounds, from: view)
        let bottom = frameView.isFlipped ? frameView.bounds.height - rect.maxY : rect.minY
        context.draw(image, in: CGRect(
            x: rect.minX * scale, y: bottom * scale, width: rect.width * scale, height: rect.height * scale
        ))
    }

    private static func makeContext(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }
}
