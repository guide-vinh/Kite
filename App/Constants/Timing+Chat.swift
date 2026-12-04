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
    /// The Chat composer's pause between Claude Code's answer to its paste and the Return that submits it (CHATSEND): a
    /// Return in the same read as the paste's end may be taken as part of the paste by a TUI that times its paste
    /// detection.
    static let chatComposerReturnDelay: Duration = .milliseconds(80)
    /// The longest the composer waits for Claude Code's output after its paste (`TerminalOutputWatch`) before the
    /// pause and Return; Claude Code redraws its prompt within tens of milliseconds.
    static let chatComposerPasteReadLimit: Duration = .seconds(1)
    /// The longest the composer says "Sending…" when the transcript does not show the prompt (Claude Code queues a
    /// message typed while it works and writes it only when the turn ends).
    static let chatComposerSendingTimeout: Duration = .seconds(4)
    /// How long a pasted image's temp file is kept after it was written (CHATIMAGE): Claude Code reads it when the
    /// prompt is sent, and may open it again later in the turn; older files go at the next launch or image send.
    static let chatImageRetention: Duration = .seconds(24 * 60 * 60)
}
