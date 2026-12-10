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

    /// A chip whose drag is switched off (its rename field open) keeps this view and loses only its drag source.
    func updateNSView(_ view: WindowMoveBlockerView, context _: Context) {
        guard let drag else {
            view.dragSource = nil
            return
        }
        if view.dragSource?.item != drag.item {
            view.dragSource = ChipDragSource(item: drag.item, handler: drag.handler)
        }
    }
}
