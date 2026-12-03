import AppKit

extension TabStripDragState {
    /// A drag state that ends a drag once the left mouse button is up (`NSEvent.pressedMouseButtons`, read on the main
    /// actor while the drag session's event loop runs).
    static func watchingTheMouse() -> TabStripDragState {
        TabStripDragState { NSEvent.pressedMouseButtons & 1 != 0 }
    }
}
