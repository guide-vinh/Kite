import AppKit

/// Keeps a drag on a view in the title-bar area from moving the window (DRAGTABS, PO on 0.1.9: dragging a file tab
/// moved the whole window and never reordered it). An empty view behind a tab chip, in no hit test, so every click,
/// hover and drag still reaches the chip.
///
/// Why: the editor tab band (and the maximized terminal panel's header) is the window's title-bar row, and a drag in
/// the title bar is run by the window server from the window's drag region, before the app sees the drag. AppKit
/// leaves a view out of that region when the view says so (`mouseDownCanMoveWindow`; SwiftUI's containers do it for
/// their gesture areas), but SwiftUI's window root hosting view drops what the AppKit views it embeds report (Kite's
/// column split view, which hosts the panes): read from AppKit on macOS 27, the region holds the chip one level below
/// the root and not at the root. So the whole row, chips included, moved the window.
///
/// What: while the pointer is over this view (its tracking area) it holds the window not movable
/// (`WindowMoveHolds`, `NSWindow.isMovable`), the documented switch the window server honours; leaving the view, or
/// the view leaving the window, drops the hold. The empty strip space (`WindowDragView`) is never covered, so it still
/// moves the window.
final class WindowMoveBlockerView: NSView {
    private var holds: WindowMoveHolds?
    private var trackingArea: NSTrackingArea?

    /// Whether this view holds its window not movable (the pointer is over it).
    var isHolding: Bool {
        holds != nil
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with _: NSEvent) {
        hold()
    }

    override func mouseExited(with _: NSEvent) {
        release()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        release() // Gone under a still pointer (a closed tab): no exit comes.
    }

    private func hold() {
        guard holds == nil, let window else {
            return
        }
        let holds = WindowMoveHolds.of(window)
        holds.take()
        self.holds = holds
    }

    private func release() {
        holds?.drop()
        holds = nil
    }
}
