/// How an expanded row and the project switcher draw each state (UX2-15): the states a collapsed tile shows as plain
/// dots (uncommitted changes, a running terminal) are the same dots, of the tile badge's size, so one state has one
/// symbol in the tile, its hover hint and the row. Pure.
extension ProjectRailGlyph {
    enum Mark: Equatable {
        /// A filled circle of this diameter.
        case dot(ScalableLength)
        /// An SF Symbol in the 13 pt glyph box.
        case symbol(String)
    }

    /// The glyph's mark; the agent glyph is `agent`'s own (`TerminalAgentKind.markSymbol`, POL2; Claude Code's sparkle
    /// when `nil`).
    func mark(agent: TerminalAgentKind? = nil) -> Mark {
        switch self {
        case .dirty: .dot(Layout.projectRailRowDirtyDotSize)
        case .terminal: .dot(Layout.projectRailTerminalBadgeSize)
        case .claude: .symbol((agent ?? .claude).markSymbol)
        case .bell: .symbol(SymbolName.terminalBell)
        }
    }
}
