/// The defects the agent fixture suite measured on today's code (step 50 X1b; the defect list in
/// `docs/slp/reports/50-peer-x1b.md`; what X4 could not fix is in `docs/slp/reports/50-peer-x4a.md`). Each entry
/// turns its check into a known issue, so the check starts failing (and the entry must go) once the defect is fixed.
enum AgentKnownIssues {
    struct Key: Hashable, Sendable {
        let engine: AgentEngineKind
        let name: String

        init(_ engine: AgentEngineKind, _ name: String) {
            self.engine = engine
            self.name = name
        }
    }

    /// Text samples whose cell count differs from the agent's (`AgentCellWidthTests`).
    /// None since step 50 X4 (the Kite engine counted a VS16 emoji such as `☑️` as 1 cell before; FR-TERM-50).
    static let widths: Set<Key> = []

    /// Glyph cases (`AgentGlyphCase.name`) drawn by a colour emoji font or with ink outside their cell
    /// (`AgentGlyphTests`).
    static let glyphs: Set<Key> = Set(glyphDefects.flatMap(\.keys))

    /// Engines that keep fewer lines than `TerminalDefaults.scrollbackLines` (`AgentScrollbackLengthTests`).
    /// None since the scrollback fix (SwiftTerm kept its own 500 lines before; it now follows the Settings length).
    static let scrollbackLength: Set<AgentEngineKind> = []
}
