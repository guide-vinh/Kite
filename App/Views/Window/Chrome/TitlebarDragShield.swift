import AppKit

/// An empty control in the window's title-bar view (above the content, over one chip) that AppKit counts as blocking
/// a window move: its area leaves the title-bar drag region the window server moves the window by (as a traffic light
/// does). In no hit test, so every click, hover and drag goes on to the content under it; not an accessibility
/// element, never first responder, never in the key view loop. Placed and sized by its `WindowMoveBlockerView`.
final class TitlebarDragShield: NSControl {
    @available(*, unavailable, message: "Made in code only")
    required init?(coder _: NSCoder) {
        nil
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    /// AppKit counts a control's area as blocking only while it accepts first responder (`refusesFirstResponder` or
    /// `acceptsFirstResponder` false take it out of the region, measured), so it keeps that and refuses to become one.
    override var canBecomeKeyView: Bool {
        false
    }

    override func becomeFirstResponder() -> Bool {
        false
    }

    override func isAccessibilityElement() -> Bool {
        false
    }

    override func accessibilityHitTest(_: NSPoint) -> Any? {
        nil
    }
}
