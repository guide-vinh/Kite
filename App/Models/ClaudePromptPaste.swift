/// What came of pasting a message to submit at a tab's Claude Code prompt (CHATSEND, `TerminalTabsViewModel
/// +ClaudePrompt`).
enum ClaudePromptPaste: Equatable {
    /// Sent as one bracketed paste; a Return may follow.
    case pasted
    /// Claude Code is not in the tab's foreground: nothing was typed.
    case claudeNotRunning
    /// The program has bracketed paste off: a paste of several lines would ask first, and a Return pressed after it
    /// would come before the text, so nothing was typed.
    case notBracketed
}
