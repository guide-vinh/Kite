import AppKit
import SwiftTerm
import Testing

/// Reads SwiftTerm's cursor as the window server shows it. SwiftTerm draws the cursor in a subview of its own
/// (`CaretView`, internal), only through its layer's delegate (`draw(_:in:)`; its `draw(_ dirtyRect:)` is empty), so
/// `cacheDisplay` never shows it. The probe finds that subview and makes the delegate call AppKit makes to fill the
/// caret's backing store, into a bitmap of its own.
@MainActor
enum SwiftTermCaretProbe {
    /// The caret colour the probe's views get, so no text or background is mistaken for it.
    static let caretColor = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    private static let scale: CGFloat = 2
    private static let bytesPerPixel = 4
    private static let caretClassName = "CaretView"
    /// A channel at least this bright (or at most `dimChannel`) counts as the caret's red.
    private static let brightChannel: UInt8 = 200
    private static let dimChannel: UInt8 = 60

    /// The caret subview, when SwiftTerm has it in the view (it is removed while DECTCEM hides the cursor).
    static func caret(of view: TerminalView) -> NSView? {
        view.subviews.first { String(describing: type(of: $0)) == caretClassName }
    }

    /// The caret is in the view, not hidden and opaque in its model layer (a blink animates only the presentation).
    static func isShown(in view: TerminalView) -> Bool {
        guard let caret = caret(of: view) else {
            return false
        }
        return !caret.isHidden && (caret.layer?.opacity ?? 0) > 0
    }

    /// The caret layer runs SwiftTerm's blink animation.
    static func isBlinking(in view: TerminalView) -> Bool {
        caret(of: view)?.layer?.animationKeys()?.isEmpty == false
    }

    /// What the caret draws now; `.nothing` when SwiftTerm shows no caret.
    static func shape(in view: TerminalView) throws -> DrawnCursorShape {
        guard isShown(in: view), let caret = caret(of: view), let layer = caret.layer else {
            return .nothing
        }
        let size = caret.bounds.size
        let width = Int((size.width * scale).rounded(.up)), height = Int((size.height * scale).rounded(.up))
        try #require(width > 2 && height > 2, "caret size \(size)")
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * bytesPerPixel,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.scaleBy(x: scale, y: scale)
        // AppKit fills the caret's backing store through this same delegate call; that store
        // (`NSViewBackingLayerContents`) cannot be rendered offscreen, so the call is made here into a bitmap.
        let delegate = try #require(layer.delegate, "the caret layer draws through its view")
        try #require(delegate.responds(to: #selector(CALayerDelegate.draw(_:in:))))
        delegate.draw?(layer, in: context)
        let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        // Memory row 0 is the top of the image (SwiftTerm's caret is not flipped: its y = 0 is the bottom edge).
        func isCaret(_ x: Int, _ y: Int) -> Bool {
            let offset = y * width * bytesPerPixel + x * bytesPerPixel
            return data[offset] >= brightChannel && data[offset + 1] <= dimChannel && data[offset + 2] <= dimChannel
                && data[offset + 3] >= brightChannel
        }
        return DrawnCursorShape(DrawnCursorShape.Probes(
            centre: isCaret(width / 2, height / 2),
            left: isCaret(1, height / 2),
            right: isCaret(width - 2, height / 2),
            top: isCaret(width / 2, 1),
            bottom: isCaret(width / 2, height - 2)
        ))
    }
}
