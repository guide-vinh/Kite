/// A request that the active editor-area terminal take the keyboard (`EditorTabsViewModel.requestTerminalFocus()`):
/// a counter that grows with each request, and the pane that was focused then (SPLIT), so only that pane's terminal
/// answers, and the other pane's never takes the keyboard when the focus moves to it later.
struct EditorTerminalFocusRequest: Sendable, Equatable {
    var count = 0
    var pane = EditorPane.primary

    /// The request as `pane`'s area sees it: the count when the request is for that pane, else 0 (no request).
    func count(for pane: EditorPane) -> Int {
        self.pane == pane ? count : 0
    }
}
