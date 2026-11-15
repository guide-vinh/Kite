import AppKit

/// The image preview's document view (UX2-57): hosts the drawn image and takes every pointer event itself (the image
/// has nothing to click), so a drag pans the image with the open and closed hand, and a pinch zooms.
@MainActor
final class ImagePanDocumentView: NSView {
    /// A pinch: the factor to scale the shown zoom by.
    var onMagnify: (@MainActor (Double) -> Void)?
    private var lastDrag: NSPoint?

    override var isFlipped: Bool {
        true // The image starts at the top left, as text does.
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return bounds.contains(local) ? self : nil
    }

    override func resetCursorRects() {
        if panScrollView?.canPan == true {
            addCursorRect(visibleRect, cursor: .openHand)
        }
    }

    override func mouseDown(with event: NSEvent) {
        guard panScrollView?.canPan == true else {
            return
        }
        lastDrag = event.locationInWindow
        NSCursor.closedHand.set()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let last = lastDrag, let scrollView = panScrollView else {
            return
        }
        let now = event.locationInWindow
        // Window coordinates grow upwards; this view is flipped, so a drag down is a positive height here.
        scrollView.pan(by: CGSize(width: now.x - last.x, height: last.y - now.y))
        lastDrag = now
    }

    override func mouseUp(with _: NSEvent) {
        guard lastDrag != nil else {
            return
        }
        lastDrag = nil
        window?.invalidateCursorRects(for: self)
        if panScrollView?.canPan == true {
            NSCursor.openHand.set()
        }
    }

    override func magnify(with event: NSEvent) {
        onMagnify?(1 + Double(event.magnification))
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        window?.invalidateCursorRects(for: self)
    }

    private var panScrollView: ImagePanScrollView? {
        enclosingScrollView as? ImagePanScrollView
    }
}
