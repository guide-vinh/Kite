/// The copy's English texts and names L2.ai.codexPill relies on: the pill mark's VoiceOver labels from
/// `App/Resources/Terminal.xcstrings` and the SF Symbol names from the app's `SymbolName` constants (named in the
/// readout; AX does not expose them).
public enum L2PillMarkLabels {
    /// `Terminal.xcstrings` `terminal.tab.claude`: the mark's label while Claude Code is the tab's foreground job.
    public static let claude = "Claude running"
    /// `Terminal.xcstrings` `terminal.tab.codex`: the mark's label while Codex is.
    public static let codex = "Codex running"
    /// `SymbolName.claudeSparkle` (`App/Constants/SymbolName+ProjectRail.swift`): Claude Code's sparkle.
    public static let claudeSymbol = "sparkle"
    /// `SymbolName.menuBarCodex` (`App/Constants/SymbolName+MenuBar.swift`, POL1): the Codex mark of the menu bar rows.
    public static let codexSymbol = "chevron.left.forwardslash.chevron.right"
}
