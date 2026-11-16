import AppKit

/// The ⌘-hover underline Kite draws over the SwiftTerm view for a path link (step 50 X4b, FR-TERM-55): one filled line
/// per given rect, in `color` (the terminal's foreground, so it follows the theme in light and dark mode). It never
/// takes a click (hit-testing passes through) and is not an accessibility element.
final class TerminalLinkUnderlineView: NSView {
    /// The lines to fill, in this view's coordinates; empty hides the view.
    private(set) var lines: [CGRect] = []
    var color: NSColor = .textColor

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

    /// Shows `lines` (hidden when empty); redraws only when they changed.
    func show(_ lines: [CGRect]) {
        guard lines != self.lines else {
            return
        }
        self.lines = lines
        isHidden = lines.isEmpty
        needsDisplay = true
    }

    override func draw(_: NSRect) {
        color.setFill()
        for line in lines {
            line.fill()
        }
    }
}
