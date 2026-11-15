import AppKit
import SwiftUI

/// Placed behind a button (its frame is the button's): shows `content` in a non-activating panel under it while
/// `isPresented` (`ClickPanelPresenter`, UX1-11), hides it otherwise and when the button goes away. `dismiss` hears the
/// presenter's own closes (a click elsewhere, Esc, the window no longer key), so `isPresented` follows.
struct ClickPanelAnchor: NSViewRepresentable {
    let isPresented: Bool
    let gap: CGFloat
    let content: AnyView
    let dismiss: () -> Void

    func makeCoordinator() -> ClickPanelPresenter {
        ClickPanelPresenter()
    }

    func makeNSView(context _: Context) -> ClickPanelAnchorView {
        ClickPanelAnchorView()
    }

    func updateNSView(_ view: ClickPanelAnchorView, context: Context) {
        context.coordinator.onDismiss = dismiss
        if isPresented {
            context.coordinator.show(content, below: view, gap: gap)
        } else {
            context.coordinator.hide()
        }
    }

    static func dismantleNSView(_: ClickPanelAnchorView, coordinator: ClickPanelPresenter) {
        coordinator.hide()
    }
}
