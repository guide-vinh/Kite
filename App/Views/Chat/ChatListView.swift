import AppKit
import SwiftUI

/// The Chat list in SwiftUI (`ChatListController`'s scroll view). Reading `listSequence` and `scrollToBottomRequest`
/// here makes SwiftUI update the list each time the view model records a change.
struct ChatListView: NSViewRepresentable {
    let chat: ChatViewModel
    let environment: ChatRowEnvironment
    let sequence: Int
    let scrollRequest: Int

    func makeCoordinator() -> ChatListController {
        ChatListController(chat: chat, environment: environment)
    }

    func makeNSView(context: Context) -> NSScrollView {
        context.coordinator.scroll
    }

    func updateNSView(_: NSScrollView, context: Context) {
        context.coordinator.update(chat: chat, environment: environment)
    }
}
