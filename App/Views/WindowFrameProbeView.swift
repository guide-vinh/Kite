import AppKit

/// The measuring view: it never takes a click.
final class WindowFrameProbeView: NSView {
    /// The frame in the window's content, from its top-leading corner; `nil` outside a window.
    var frameFromWindowTop: CGRect? {
        guard let content = window?.contentView else {
            return nil
        }
        let frame = convert(bounds, to: content)
        return content.isFlipped
            ? frame
            : CGRect(x: frame.minX, y: content.bounds.height - frame.maxY, width: frame.width, height: frame.height)
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }
}
