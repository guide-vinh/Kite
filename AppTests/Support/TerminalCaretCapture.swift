import AppKit

/// Draws SwiftTerm's cursor into a capture of its view (brief 50 W3 item 1). SwiftTerm draws the cursor in a subview of
/// its own (`CaretView`, internal), only through that subview's layer delegate: its `draw(_ dirtyRect:)` is empty, so
/// `cacheDisplay` leaves the cursor out, while the window server shows the layer. Here the caret draws over its frame,
/// as the screen composites it.
///
/// Deterministic: the caret is drawn from its model state, so a blinking cursor is always in its "on" half. Hollow or
/// solid, and the shape, are what SwiftTerm draws for the view's focus and style.
@MainActor
enum TerminalCaretCapture {
    private static let caretClassName = "CaretView"

    /// `capture` (of `view.bounds`) with the shown caret of `view` drawn over it; `capture` itself when there is none.
    static func withCaret(of view: NSView, over capture: NSBitmapImageRep) -> NSBitmapImageRep {
        guard let caret = view.subviews.first(where: { String(describing: type(of: $0)) == caretClassName }),
              !caret.isHidden, let layer = caret.layer, layer.opacity > 0, let image = capture.cgImage,
              view.bounds.width > 0, view.bounds.height > 0,
              let context = CGContext(
                  data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else {
            return capture
        }
        // A plain bitmap context: y grows upwards from the bottom edge, as in the (unflipped) caret and its frame.
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let scale = CGFloat(image.width) / view.bounds.width
        let frame = caret.frame
        let bottom = view.isFlipped ? view.bounds.height - frame.maxY : frame.minY
        context.translateBy(x: frame.minX * scale, y: bottom * scale)
        context.scaleBy(x: scale, y: scale)
        // AppKit fills the caret's backing store through this same delegate call; that store cannot be rendered
        // offscreen (`CALayer.render(in:)` draws nothing for it), so the call is made into the capture.
        layer.delegate?.draw?(layer, in: context)
        return context.makeImage().map(NSBitmapImageRep.init(cgImage:)) ?? capture
    }
}
