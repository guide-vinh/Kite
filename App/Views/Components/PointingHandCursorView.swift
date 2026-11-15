import AppKit

/// Shows the pointing-hand cursor over its bounds through a cursor rect (UX1-13): the window sets the cursor on the way
/// in and restores it on the way out, so nothing can stay pushed when an exit never comes (a popup's scrim over the
/// button, the view rebuilt by a project switch) and no extra exit can pop another view's cursor. Takes no click.
final class PointingHandCursorView: NSView {
    /// The rect the cursor applies in: all of this view.
    var cursorRect: NSRect {
        bounds
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    /// A moved or resized button moves its cursor rect along.
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        window?.invalidateCursorRects(for: self)
    }

    override func setFrameOrigin(_ newOrigin: NSPoint) {
        super.setFrameOrigin(newOrigin)
        window?.invalidateCursorRects(for: self)
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(cursorRect, cursor: .pointingHand)
    }
}
