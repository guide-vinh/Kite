/// Which way `TerminalSession.jumpToPrompt(_:)` moves through the prompts the shell marked (FR-TERM-22).
public enum TerminalPromptDirection: Sendable, Equatable, CaseIterable {
    /// The prompt above the view's top row (older output).
    case previous
    /// The prompt below the view's top row (newer output).
    case next
}
