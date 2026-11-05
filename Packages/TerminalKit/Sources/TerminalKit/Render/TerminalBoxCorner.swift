/// The two arms a rounded corner (U+256D–U+2570) joins.
enum TerminalBoxCorner: Sendable, Equatable {
    /// `╭`
    case downRight
    /// `╮`
    case downLeft
    /// `╯`
    case upLeft
    /// `╰`
    case upRight
}
