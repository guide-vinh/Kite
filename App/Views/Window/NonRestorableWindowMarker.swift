import AppKit
import SwiftUI

/// Turns off state restoration for the window it is placed in (as `ProjectWindowObserverView` does for project
/// windows): a window left open at quit does not come back at the next launch, where it would keep SwiftUI from opening
/// the Welcome window. Draws nothing.
struct NonRestorableWindowMarker: NSViewRepresentable {
    func makeNSView(context _: Context) -> MarkerView {
        MarkerView()
    }

    func updateNSView(_: MarkerView, context _: Context) {}

    /// Sets `isRestorable = false` on every window it moves into.
    final class MarkerView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.isRestorable = false
        }
    }
}
