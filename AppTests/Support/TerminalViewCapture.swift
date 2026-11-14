import AppKit

/// Draws real SwiftTerm views into a window capture from captures of their own (step 22 fix round B1).
///
/// SwiftTerm 1.19.0 draws its glyphs with `CTFontDrawGlyphs` (`AppleTerminalView.swift`, `drawTerminalContents`) and
/// never sets the context's text matrix, which is not part of the graphics state. In the window's `cacheDisplay` the
/// terminal draws into the one bitmap context shared with every view drawn before it and inherits the text matrix
/// they left: its glyphs come out upside down and its rows in reverse order, while its cell backgrounds (plain fills)
/// stay in place. On screen AppKit draws the terminal's layer into a context of its own, and that layer's backing
/// store is correct (evidence: `docs/slp/reports/22-font-size.md`, fix round B). A capture of the terminal view alone
/// is such a fresh context too, so it shows what the screen shows.
@MainActor
enum TerminalViewCapture {
    /// `capture` with each visible view of `views` captured alone, flattened onto its layer's background color
    /// (SwiftTerm leaves default-background cells transparent over that color), and drawn over the view's place.
    static func overlay(_ views: [NSView], on capture: NSBitmapImageRep, frameView: NSView) -> NSBitmapImageRep? {
        guard let image = capture.cgImage, let context = makeContext(width: image.width, height: image.height) else {
            return nil
        }
        let scale = CGFloat(image.width) / frameView.bounds.width
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        for view in views where view.window === frameView.window && !view.isHiddenOrHasHiddenAncestor {
            guard let alone = captureAlone(view)?.cgImage else {
                continue
            }
            let rect = frameView.convert(view.bounds, from: view)
            let flippedY = frameView.isFlipped ? frameView.bounds.height - rect.maxY : rect.minY
            context.draw(alone, in: CGRect(
                x: rect.minX * scale, y: flippedY * scale, width: rect.width * scale, height: rect.height * scale
            ))
        }
        return context.makeImage().map(NSBitmapImageRep.init(cgImage:))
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
