/// Makes the Chat view model of a tab whose Chat is opened (CHATVIEW). Whoever opens Chat (the tab's pane) owns the
/// view model it returns and calls `close()` when Chat closes; nothing is read while none is open.
struct ChatViewModelFactory {
    let services: ChatServices

    @MainActor
    func make() -> ChatViewModel {
        ChatViewModel(services: services)
    }
}
