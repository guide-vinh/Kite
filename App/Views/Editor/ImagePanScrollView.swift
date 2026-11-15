import AppKit

/// The image preview's scroll view (UX2-57): its scrollers stay on screen whenever the image is larger than the pane
/// (legacy style, whatever the system's "Show scroll bars" setting, so a zoomed image never just looks cut off), and
/// the document always fills the visible area so a smaller image stays centred. The document view pans on drag.
@MainActor
final class ImagePanScrollView: NSScrollView {
    /// The size the image needs, padding included; the document is never smaller than the visible area.
    var contentExtent: CGSize = .zero {
        didSet {
            if contentExtent != oldValue {
                tile()
                if let documentView {
                    window?.invalidateCursorRects(for: documentView) // The open hand follows `canPan`.
                }
            }
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        hasHorizontalScroller = true
        hasVerticalScroller = true
        autohidesScrollers = true
        drawsBackground = false
        super.scrollerStyle = .legacy
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    /// Always legacy: AppKit sets the system's preferred style again when that setting changes.
    override var scrollerStyle: NSScroller.Style {
        get { super.scrollerStyle }
        set { super.scrollerStyle = .legacy }
    }

    override func tile() {
        super.tile()
        guard let document = documentView else {
            return
        }
        let visible = contentView.bounds.size
        let size = CGSize(
            width: max(contentExtent.width, visible.width), height: max(contentExtent.height, visible.height)
        )
        if document.frame.size != size {
            document.setFrameSize(size)
            super.tile() // The scrollers follow the new size.
        }
    }

    /// Whether the image is larger than the visible area in either direction (it can be panned).
    var canPan: Bool {
        let visible = contentView.bounds.size
        return contentExtent.width > visible.width || contentExtent.height > visible.height
    }

    /// Moves the visible area by `delta` the way a drag of the image by `delta` does: the image follows the pointer.
    func pan(by delta: CGSize) {
        guard let document = documentView else {
            return
        }
        let visible = contentView.bounds
        let maxX = max(0, document.frame.width - visible.width)
        let maxY = max(0, document.frame.height - visible.height)
        let origin = NSPoint(
            x: min(max(visible.origin.x - delta.width, 0), maxX),
            y: min(max(visible.origin.y - delta.height, 0), maxY)
        )
        contentView.scroll(to: origin)
        reflectScrolledClipView(contentView)
    }
}
