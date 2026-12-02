/// Timing of the Chat view (CHATVIEW).
extension Timing {
    /// How long a click on a code block's Copy button shows "Copied".
    static let chatCopiedFeedback: Duration = .milliseconds(1200)
    /// How often each tab whose Chat is open reads its session facts again (`TerminalChatViewModel`): the footer's
    /// "Working · tool", and `/clear` or `/resume` switching the transcript, also with the menu bar and board closed.
    /// The project rail's probe interval, so both follow the agent at the same pace.
    static let chatFactsPollInterval: Duration = projectRailActivityPollInterval
    /// How long the Chat list measures deferred rows per turn of the main run loop (`ChatListController+Deferred`),
    /// well inside the 16 ms append budget (design §7).
    static let chatDeferredMeasureSlice: Duration = .milliseconds(4)
}
