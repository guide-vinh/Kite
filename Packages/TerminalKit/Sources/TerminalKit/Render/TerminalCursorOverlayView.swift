import AppKit

/// The blinking cursor's own layer (brief T17 round B4, TE-PERF-05): a small subview of `TerminalGridView` over the
/// cursor's cells that shows the grid's pixels there with the cursor drawn. While the cursor blinks the grid's own
/// content is drawn without it, and a blink only shows or hides this view: no row is drawn again, so a blink costs a
/// Core Animation commit instead of a layer display. It never takes events (`hitTest` returns nil) and is not an
/// accessibility element.
@MainActor
final class TerminalCursorOverlayView: NSView {
    /// Draws the grid's pixels of `rect` (in the grid view's coordinates) with the cursor shown into `context`, whose
    /// user space is the grid view's.
    var drawContent: ((_ rect: CGRect, _ context: CGContext) -> Void)?
    /// How many times the overlay was asked to draw again (read by tests).
    private(set) var redrawRequests = 0

    /// The "on" half of the blink: the overlay is opaque; in the "off" half it is fully transparent. A blink changes
    /// only the layer's opacity: hiding the view (`isHidden`) would make AppKit redraw the grid under it.
    var isPhaseOn: Bool {
        get { alphaValue > 0 }
        set {
            if newValue != isPhaseOn {
                alphaValue = newValue ? 1 : 0
            }
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        isHidden = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    /// Opaque only in the "on" half: the renderer fills every pixel then; in the "off" half AppKit must draw the grid
    /// under it (e.g. `cacheDisplay`).
    override var isOpaque: Bool {
        isPhaseOn
    }

    /// The grid's pixels under the overlay changed: draw it again.
    func requestRedraw() {
        redrawRequests += 1
        needsDisplay = true
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    /// Draws only the overlay's own bounds (brief KX-06): when the grid view invalidates a rect larger than the
    /// overlay (a scroll invalidates its whole bounds), AppKit hands this view that whole rect, in this view's
    /// coordinates, as `dirtyRect`, and the context's clip is not cut to the overlay either; drawing it as given drew
    /// every cell of the grid into the overlay on every frame of a stream.
    override func draw(_ dirtyRect: NSRect) {
        let rect = dirtyRect.intersection(bounds)
        guard !rect.isEmpty, let context = NSGraphicsContext.current?.cgContext else {
            return
        }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: -frame.minX, y: -frame.minY)
        drawContent?(rect.offsetBy(dx: frame.minX, dy: frame.minY), context)
    }
}
