import AppKit
import SwiftTerm

/// Draws real SwiftTerm views into a window capture from captures of their own (step 22 fix round B1).
///
/// SwiftTerm 1.19.0 draws its glyphs with `CTFontDrawGlyphs` (`AppleTerminalView.swift`, `drawTerminalContents`) and
/// never sets the context's text matrix, which is not part of the graphics state. In the window's `cacheDisplay` the
/// terminal draws into the one bitmap context shared with every view drawn before it and inherits the text matrix
/// they left: its glyphs come out upside down and its rows in reverse order, while its cell backgrounds (plain fills)
/// stay in place. On screen AppKit draws the terminal's layer into a context of its own, and that layer's backing
/// store is correct (evidence: `docs/slp/reports/22-font-size.md`, fix round B). A capture of the terminal view alone
/// is such a fresh context too, so it shows what the screen shows.
///
/// Brief 49 fix round 2, R1: the window's pass also lets SwiftTerm draw *outside* its bounds. With more lines than
/// rows (a restored tab's output, `p5-restored-tab-*`) its upside-down rows land above the view, mirrored, and its
/// default-background fill (white in that context) covers the panel around it; only the view's own rect was then
/// covered by the overlay. So the terminal views are hidden while the window draws (`hide` / `show`) and only their
/// own captures are drawn, as the screen composites their layers.
///
/// Brief 49 fix round 3: SwiftTerm clips itself (`clipsToBounds = true` in its setup), but the failed-command marks
/// then turned that off so they could sit in the padding left of the view (since the Lead's fix they sit beside it, in
/// its superview, and SwiftTerm stays clipped; the clip below is kept as a guard). Renders that
/// leave their SwiftTerm views to the window's pass (`t-panel`, `f-terminal`, `themes-overview`, …) then got its
/// background, and in the window's shared context its scrolled-off rows, drawn above the view over the tab strip.
/// So every SwiftTerm view the window's pass draws is clipped to its bounds for that pass (`clip` / `unclip`), as
/// SwiftTerm itself sets it; marks of such a view are clipped with it (renders with marks pass `terminalViews`).
@MainActor
enum TerminalViewCapture {
    /// Every SwiftTerm view under `view` (not the subviews of one).
    static func swiftTermViews(under view: NSView) -> [NSView] {
        view.subviews.flatMap { subview in
            subview is TerminalView ? [subview] : swiftTermViews(under: subview)
        }
    }

    /// Clips each view of `views` that does not clip to its bounds; returns those it changed.
    static func clip(_ views: [NSView]) -> [NSView] {
        let unclipped = views.filter { !$0.clipsToBounds }
        unclipped.forEach { $0.clipsToBounds = true }
        return unclipped
    }

    /// Lets `views` draw outside their bounds again (after `clip`).
    static func unclip(_ views: [NSView]) {
        views.forEach { $0.clipsToBounds = false }
    }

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

    /// `capture` with each visible view of `views` captured alone, flattened onto its layer's background color
    /// (SwiftTerm leaves default-background cells transparent over that color), and drawn over the view's place.
    static func overlay(_ views: [NSView], on capture: NSBitmapImageRep, frameView: NSView) -> NSBitmapImageRep? {
        guard let image = capture.cgImage, let context = makeContext(width: image.width, height: image.height) else {
            return nil
        }
        let scale = CGFloat(image.width) / frameView.bounds.width
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        for view in views where view.window === frameView.window && !view.isHiddenOrHasHiddenAncestor {
            draw(view, into: context, scale: scale, frameView: frameView)
            // Subviews outside the view's bounds (SwiftTerm's failure marks in the left padding) were hidden with it
            // during the window's pass (`hide`): each is drawn on its own as well.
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

    /// The view drawn on its own with SwiftTerm's cursor, flattened onto its layer's background color when it has one.
    static func captureAlone(_ view: NSView) -> NSBitmapImageRep? {
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return nil
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        // The cursor, which `cacheDisplay` leaves out (`TerminalCaretCapture`).
        let drawn = TerminalCaretCapture.withCaret(of: view, over: bitmap)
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
