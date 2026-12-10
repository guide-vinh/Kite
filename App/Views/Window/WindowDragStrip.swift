import AppKit
import SwiftUI

/// Title-bar behaviour for empty space in the main column's top row (there is no title band): the whole row while no
/// editor tab is open, and the space right of the tabs in the editor tab strip otherwise. Dragging it moves the
/// window; a double-click runs the system's title-bar double-click action (see `WindowDragView`).
/// `WindowDragGesture` would need macOS 15.
struct WindowDragStrip: NSViewRepresentable {
    func makeNSView(context _: Context) -> WindowDragView {
        WindowDragView()
    }

    func updateNSView(_: WindowDragView, context _: Context) {}
}
