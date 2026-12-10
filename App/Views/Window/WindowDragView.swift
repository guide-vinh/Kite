import AppKit

/// An empty view that acts as the title bar: dragging it moves the window and a double-click on it runs the system's
/// title-bar double-click action (zoom, minimize or nothing, per Desktop & Dock). Used only for the main column's top
/// row (`WindowDragStrip`), so the tree, terminal and other content never start window drags (unlike
/// `isMovableByWindowBackground`).
///
/// Standard AppKit behaviour, no event handling of its own: the row lies in the title-bar area, the window hit-tests a
/// mouse-down there and, when this view is the frontmost view at the point (an overlay above it gets the click
/// instead), AppKit moves the window (`mouseDownCanMoveWindow`) and runs the double-click action itself. Hosted tests
/// (`EditorTopRowTests`) show AppKit zooming on a double-click here even when `mouseDown` is overridden, so handling
/// it here as well would run the action twice. For the hit test to reach this view, the SwiftUI top row sits above the
/// content below it (`WorkspaceView`) and the toolbar has no title item over the row (`WindowChromeModifier`).
final class WindowDragView: NSView {
    override var mouseDownCanMoveWindow: Bool {
        true
    }
}
