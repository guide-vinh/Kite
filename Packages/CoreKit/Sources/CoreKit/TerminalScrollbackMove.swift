/// Where `TerminalSession.moveViewport(_:)` takes the view through the scrollback (KX-03): only the view moves, nothing
/// is sent to the program.
public enum TerminalScrollbackMove: Sendable, Equatable, CaseIterable {
    /// One screen towards older lines, keeping one line of the old view (⌘PgUp).
    case pageUp
    /// One screen back towards the live bottom, keeping one line of the old view (⌘PgDn).
    case pageDown
    /// The oldest line of the scrollback (⌘Home).
    case top
    /// The live screen (⌘End).
    case bottom
}
