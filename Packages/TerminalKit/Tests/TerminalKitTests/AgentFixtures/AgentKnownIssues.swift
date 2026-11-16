/// The defects the agent fixture suite measured on today's code (step 50 X1b; the defect list in
/// `docs/slp/reports/50-peer-x1b.md`, to be fixed in X4). Each entry turns its check into a known issue, so the
/// check starts failing (and the entry must go) once the defect is fixed.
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
    /// The Kite engine counts a VS16 emoji (`☑️`, `⚠️`) by its base scalar: 1 cell where the agent assumes 2.
    static let widths: Set<Key> = [Key(.kite, "vs16-ballot-box"), Key(.kite, "vs16-sign")]

    /// Glyph cases (`AgentGlyphCase.name`) drawn by a colour emoji font or with ink outside their cell
    /// (`AgentGlyphTests`).
    static let glyphs: Set<Key> = Set(glyphDefects.flatMap(\.keys))

    /// Engines that keep fewer lines than `TerminalDefaults.scrollbackLines` (`AgentScrollbackLengthTests`).
    /// None since the scrollback fix (SwiftTerm kept its own 500 lines before; it now follows the Settings length).
    static let scrollbackLength: Set<AgentEngineKind> = []
}
