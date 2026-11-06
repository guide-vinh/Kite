import AppKit

/// Draws nothing. Lets the snapshot harness wait for the card's real completion instead of a fixed time.
final class PopupSettledMarkerView: NSView {
    var hasSettled = false
}
