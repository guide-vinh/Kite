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

    var mark: Mark {
        switch self {
        case .dirty: .dot(Layout.projectRailRowDirtyDotSize)
        case .terminal: .dot(Layout.projectRailTerminalBadgeSize)
        case .claude: .symbol(SymbolName.claudeSparkle)
        case .bell: .symbol(SymbolName.terminalBell)
        }
    }
}
