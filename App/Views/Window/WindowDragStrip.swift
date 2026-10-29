import AppKit
import SwiftUI

/// The empty strip at the top of the main column, as high as the traffic-light row: dragging it moves the window
/// (there is no title band to drag). `WindowDragGesture` would need macOS 15.
struct WindowDragStrip: NSViewRepresentable {
    func makeNSView(context _: Context) -> WindowDragView {
        WindowDragView()
    }

    func updateNSView(_: WindowDragView, context _: Context) {}
}
