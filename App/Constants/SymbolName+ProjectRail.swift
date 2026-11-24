/// SF Symbols of the project rail.
extension SymbolName {
    /// The Claude-running badge's glyph.
    static let claudeSparkle = "sparkle"
    /// A Codex session's mark (POL1, POL2): a neutral code glyph, not Claude Code's sparkle and no brand logo. The
    /// terminal pill and the menu bar row both show it (`TerminalAgentKind.markSymbol`).
    static let codexMark = "chevron.left.forwardslash.chevron.right"
    /// The footer's Open Folder… button.
    static let railOpenFolder = "plus"
    /// The footer's recent projects menu.
    static let railRecentProjects = "clock.arrow.circlepath"
    /// The popover's uncommitted-changes line (a filled dot in `RailDirty`).
    static let railDirtyDot = "circle.fill"
    /// The popover's terminal line, and the expanded row's terminal glyph.
    static let railTerminal = "apple.terminal"
    /// The footer's Expand Rail button (collapsed) and Collapse Rail row (expanded): `sidebar.leading` (Floating Glass
    /// spec §2, §7), a window with its leading panel marked.
    static let railToggle = "sidebar.leading"
    /// The trailing chevron of the expanded footer's Recent Projects row (it opens a menu).
    static let railMenuChevron = "chevron.right"
    /// The expanded overflowing rail's "N more projects" row (it opens the project switcher, UX2-16).
    static let railMoreProjects = "ellipsis.circle"
    /// The coordinator tile at the top of the rail (step 52): three connected points, one session coordinating others.
    static let railCoordinator = "point.3.connected.trianglepath.dotted"
}
