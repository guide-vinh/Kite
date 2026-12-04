import Foundation

/// LIVEFREE (`--mode background`).
extension Limits {
    /// Sample points per side when `WindowCoverage` measures how much of the copy's window shows.
    public static let coverageGrid = 40
    /// LF.chatsend: the window width (points) of the narrow screenshot; below twice the Chat pane's 300 pt the pane
    /// covers the terminal area (`Layout.chatPaneMinWidth`).
    public static let chatSendNarrowWidth = 560
    /// LF.chatsend: the most window texts logged when the Chat's content is not found.
    public static let chatSendLoggedTexts = 60
    /// LF.chatsend: the most terminal characters logged when the stub's echo does not match.
    public static let chatSendLoggedCharacters = 1500
}
