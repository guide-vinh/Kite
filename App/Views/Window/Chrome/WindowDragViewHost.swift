import AppKit
import SwiftUI

/// The `WindowDragView` behind a `WindowDragStrip`.
struct WindowDragViewHost: NSViewRepresentable {
    func makeNSView(context _: Context) -> WindowDragView {
        WindowDragView()
    }

    func updateNSView(_: WindowDragView, context _: Context) {}
}
