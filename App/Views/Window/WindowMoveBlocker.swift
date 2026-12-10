import SwiftUI

/// SwiftUI bridge to `WindowMoveBlockerView`: put it behind a view in the title-bar area (`.background`) so a press on
/// that view is never a window move; with `drag`, a drag on it starts that chip's AppKit drag (`ChipDragSource`).
struct WindowMoveBlocker: NSViewRepresentable {
    /// The chip's tab and its strip's handler; `nil` for a button (Info, Chat).
    var drag: (item: TabStripDragState.Item, handler: TabStripDragHandler)?

    func makeNSView(context _: Context) -> WindowMoveBlockerView {
        let view = WindowMoveBlockerView()
        view.dragSource = drag.map { ChipDragSource(item: $0.item, handler: $0.handler) }
        return view
    }

    func updateNSView(_ view: WindowMoveBlockerView, context _: Context) {
        if let drag, view.dragSource?.item != drag.item {
            view.dragSource = ChipDragSource(item: drag.item, handler: drag.handler)
        }
    }
}
