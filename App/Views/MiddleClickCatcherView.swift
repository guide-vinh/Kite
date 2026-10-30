import AppKit

/// A transparent view that reports middle-button clicks (button 2, e.g. a mouse wheel press) and lets every other
/// event through: it takes part in hit testing only for "other mouse" events, so left clicks, right clicks (context
/// menus), hovering and scrolling reach the views under it. SwiftUI has no middle-click gesture.
final class MiddleClickCatcherView: NSView {
    /// AppKit's button number of the middle mouse button.
    static let middleButtonNumber = 2

    var onMiddleClick: (() -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let event = NSApp.currentEvent, Self.isOtherMouseEvent(event.type) else {
            return nil
        }
        return super.hitTest(point)
    }

    override func otherMouseDown(with _: NSEvent) {
        // Handled on mouse up (as a click); taking the down keeps the up for this view.
    }

    override func otherMouseUp(with event: NSEvent) {
        if Self.isMiddleClick(event) {
            onMiddleClick?()
        } else {
            super.otherMouseUp(with: event)
        }
    }

    /// Whether `event` releases the middle button (AppKit sends the up to the view that took the down).
    static func isMiddleClick(_ event: NSEvent) -> Bool {
        event.type == .otherMouseUp && event.buttonNumber == middleButtonNumber
    }

    private static func isOtherMouseEvent(_ type: NSEvent.EventType) -> Bool {
        type == .otherMouseDown || type == .otherMouseUp || type == .otherMouseDragged
    }
}
