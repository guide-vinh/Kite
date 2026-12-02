/// The kind of a `ChatItemKind.systemNote`.
public enum ChatSystemNoteKind: Sendable, Equatable {
    /// A local slash command the user ran (`/model`, `/clear`, …); the note's text is the command line.
    case localCommand
    /// The printed output of a local slash command.
    case commandOutput
    /// How long the agent's turn took.
    case turnDuration(milliseconds: Int)
    /// The user interrupted the agent.
    case interruption
    /// An informational message of Claude Code.
    case informational
    /// Another `system` record, by its `subtype`.
    case other(subtype: String)
}
