/// What the Command History card shows instead of its list (FR-TERM-21).
enum CommandHistoryMessage: Equatable, Sendable {
    /// The saved history could not be read: its message, with Clear History… next to it.
    case error(String)
    /// The project has no command yet and a note explains why none can come (`CommandHistoryNotice`).
    case notice(CommandHistoryNotice)
    /// The project has no command yet.
    case empty
    /// The filter matches no command.
    case noMatches
}
