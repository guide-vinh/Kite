import AppKit

/// The drop highlight of a terminal view (step 50 W2): an accent edge with a faint accent wash over the whole view,
/// shown only while a drag the terminal takes hovers over it. Semantic colours (`controlAccentColor`), resolved when it
/// draws, so it follows light and dark mode and the user's accent. It never takes a click (hit-testing passes through)
/// and is not an accessibility element.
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

    override func draw(_: NSRect) {
        let inset = TerminalTransferLayout.highlightBorderWidth / 2
        let radius = TerminalTransferLayout.highlightCornerRadius
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: radius, yRadius: radius)
        NSColor.controlAccentColor.withAlphaComponent(TerminalTransferLayout.highlightFillOpacity).setFill()
        shape.fill()
        NSColor.controlAccentColor.setStroke()
        shape.lineWidth = TerminalTransferLayout.highlightBorderWidth
        shape.stroke()
    }
}
