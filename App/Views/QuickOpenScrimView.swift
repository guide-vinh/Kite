import AppKit

/// Quick Open's click catcher behind the card: an empty view over the whole window content, the title-bar row
/// included, that dismisses Quick Open on a mouse-down (`onDismiss`).
///
/// An AppKit view rather than a SwiftUI tap gesture: the window delivers the mouse-down straight to this view, wherever
/// it is, so no tab or `WindowDragView` under it gets the click, and it refuses window moves
/// (`mouseDownCanMoveWindow`), so a press on it in the title-bar row is not taken as a window drag (the root hosting
/// view, which a SwiftUI scrim is hit as, answers yes). The traffic lights stay usable: they live in the title-bar
/// container, outside the content view, and the window's hit test reaches them before anything in the content view
/// (`QuickOpenTopRowHitTests`).
final class QuickOpenScrimView: NSView {
    var onDismiss: (() -> Void)?

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    /// A click on the scrim of a window that is not key still dismisses: otherwise AppKit only activates the window
    /// with it and, in the title-bar row, handles it as a title-bar click (a double-click there zoomed the window in
    /// the full hosted test run, where the test window is not key).
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with _: NSEvent) {
        onDismiss?()
    }
}
