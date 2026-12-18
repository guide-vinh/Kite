import Foundation

/// LIVEFREE (`--mode background`).
public extension Limits {
    /// Sample points per side when `WindowCoverage` measures how much of the copy's window shows.
    static let coverageGrid = 40
    /// LF.chatsend: the window width (points) of the narrow screenshot; below twice the Chat pane's 300 pt the pane
    /// covers the terminal area (`Layout.chatPaneMinWidth`).
    static let chatSendNarrowWidth = 560
    /// LF.chatsend: the most window texts logged when the Chat's content is not found.
    static let chatSendLoggedTexts = 60
    /// LF.chatsend: the most terminal characters logged when the stub's echo does not match.
    static let chatSendLoggedCharacters = 1500
}
