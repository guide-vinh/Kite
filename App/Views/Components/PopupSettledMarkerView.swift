import AppKit

/// Draws nothing. Lets the snapshot harness wait for the card's real completion instead of a fixed time. It never
/// takes a click: it lies under the whole popup layer, so once the scrim lets a click through (UX1-05, UX1-06) it would
/// otherwise swallow it.
final class PopupSettledMarkerView: NSView {
    var hasSettled = false

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }
}
