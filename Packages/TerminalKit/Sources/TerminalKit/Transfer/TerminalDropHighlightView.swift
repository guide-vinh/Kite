import AppKit

/// The drop highlight of a terminal view (step 50 W2): an accent edge over a faint accent wash, shown only while a drag
/// the terminal takes hovers over it. Semantic colours (`controlAccentColor`), resolved when it draws, so it follows
/// light and dark mode and the user's accent. It never takes a click (hit-testing passes through) and is not an
/// accessibility element.
///
/// Step 50 X4b: it is drawn in the content padding **around** the terminal view, never over a cell (the 2 pt edge
/// used to cover the first column's glyphs): it sits above the view in the view's superview, `highlightOutset` larger
/// on every side, and paints only the band outside the view's frame. Both views clip their own drawing, so the band
/// can only live in the superview (as the failed-command marks do).
final class TerminalDropHighlightView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isHidden = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    /// Placed around `view` in `view`'s superview (above it), `highlightOutset` larger on every side; taken out while
    /// `view` has no superview.
    func place(around view: NSView) {
        guard let host = view.superview else {
            removeFromSuperview()
            return
        }
        if superview !== host {
            host.clipsToBounds = false
            host.addSubview(self, positioned: .above, relativeTo: view)
        }
        let outset = TerminalTransferLayout.highlightOutset
        let frame = view.frame.insetBy(dx: -outset, dy: -outset)
        if self.frame != frame {
            self.frame = frame
            needsDisplay = true
        }
    }

    /// The terminal view's frame in this view's coordinates: nothing is painted inside it.
    var cellArea: CGRect {
        bounds.insetBy(dx: TerminalTransferLayout.highlightOutset, dy: TerminalTransferLayout.highlightOutset)
    }

    override func draw(_: NSRect) {
        let layout = TerminalTransferLayout.self
        let inset = layout.highlightBorderWidth / 2
        let radius = layout.highlightCornerRadius
        let band = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        band.append(NSBezierPath(rect: cellArea))
        band.windingRule = .evenOdd
        NSColor.controlAccentColor.withAlphaComponent(layout.highlightFillOpacity).setFill()
        band.fill()
        let edge = NSBezierPath(
            roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: radius - inset, yRadius: radius - inset
        )
        NSColor.controlAccentColor.setStroke()
        edge.lineWidth = layout.highlightBorderWidth
        edge.stroke()
    }
}
