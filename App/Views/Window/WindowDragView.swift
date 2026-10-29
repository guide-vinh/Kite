import AppKit

/// An empty view that moves the window when dragged (`mouseDownCanMoveWindow`). Used only for the main column's
/// top strip, so the tree, terminal and other content never start window drags (unlike
/// `isMovableByWindowBackground`).
final class WindowDragView: NSView {
    override var mouseDownCanMoveWindow: Bool {
        true
    }
}
