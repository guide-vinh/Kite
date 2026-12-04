import SwiftUI

/// SwiftUI bridge to `WindowMoveBlockerView`: put it behind a view in the title-bar area (`.background`) so a press on
/// that view is never a window move.
struct WindowMoveBlocker: NSViewRepresentable {
    func makeNSView(context _: Context) -> WindowMoveBlockerView {
        WindowMoveBlockerView()
    }

    func updateNSView(_: WindowMoveBlockerView, context _: Context) {}
}
