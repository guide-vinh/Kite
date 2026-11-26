import CoreKit

/// A command the host's menus or shortcuts send to a terminal with `TerminalSurface.perform(_:)`. The package binds
/// no keys of its own beyond the terminal's input.
public enum TerminalAction: Sendable, Equatable {
    /// Shows the terminal's find bar.
    case showFind
    /// Clears the scrollback and the screen; the prompt line stays.
    case clear
    /// Scrolls to the previous or next prompt the shell marked.
    case jumpToPrompt(TerminalPromptDirection)
    /// Scrolls to the previous or next agent turn (G7) and briefly marks its row.
    case jumpToAgentTurn(TerminalPromptDirection)
    /// Copies the selection without box borders, agent markers and trailing spaces.
    case copyClean
    /// Selects the last finished command's output.
    case selectLastCommandOutput
    /// Pages the view through the scrollback or returns it to the live screen.
    case moveViewport(TerminalScrollbackMove)
}
