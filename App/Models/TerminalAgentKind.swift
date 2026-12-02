import CoreKit

/// An AI agent CLI Kite recognises as a terminal tab's foreground job (step 50 A2): the pill's sparkle and the rail's
/// AI state. Claude Code and Codex count alike; the kind only names which one runs (VoiceOver, the rail's row).
/// The raw value is the kind as a tab record remembers it (G4, `TerminalTabRecord.agentKind`).
enum TerminalAgentKind: String, Sendable, Equatable, CaseIterable {
    case claude
    case codex

    /// The CLI's executable name, as the rail's expanded row shows it ("main · codex").
    var processName: String {
        switch self {
        case .claude: "claude"
        case .codex: "codex"
        }
    }

    /// The same tool as CoreKit names it (the resume line, `AgentResumeLine`).
    var toolKind: AgentToolKind {
        switch self {
        case .claude: .claude
        case .codex: .codex
        }
    }

    /// The agent's own glyph, the one source for the terminal pill and the menu bar row (POL1, POL2): Claude Code's
    /// sparkle, Codex's neutral code glyph; no agent borrows another's mark.
    var markSymbol: String {
        switch self {
        case .claude: SymbolName.claudeSparkle
        case .codex: SymbolName.codexMark
        }
    }

    /// The agent among a foreground job's processes, by CoreKit's one rule (`TerminalForegroundActivity.agent`, which
    /// Shift-Return shares, CODEXNL): TerminalKit's path rule (`includesClaude`, `includesCodex`), or a process whose
    /// name is the CLI's executable name, ignoring case. Claude wins when both run.
    static func detect(processNames: [String], includesClaude: Bool, includesCodex: Bool) -> TerminalAgentKind? {
        let activity = TerminalForegroundActivity.running(
            processNames: processNames, includesClaude: includesClaude, includesCodex: includesCodex
        )
        return switch activity.agent {
        case .claude: .claude
        case .codex: .codex
        case nil: nil
        }
    }
}
