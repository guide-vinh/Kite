import SwiftUI

/// A session row's leading mark (step 51), the terminal pill's: the agent's glyph (`symbol(for:)`: Claude Code's
/// sparkle in `ClaudeBadge`, Codex's own neutral code glyph, POL1), with the quiet "working" ring around it while the
/// agent works (`TerminalPillWorkingRing`: the percentage when known, else the turning arc). Hidden from VoiceOver: the
/// row's label says the agent and the state.
struct MenuBarSessionMark: View {
    let state: MenuBarSessionState
    let agent: TerminalAgentKind
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Image(systemName: Self.symbol(for: agent))
            .uiFont(Typography.terminalPillClaude)
            .foregroundStyle(agent == .claude ? palette.claudeBadge : palette.secondaryLabel)
            .overlay {
                if case let .working(progress) = state {
                    TerminalPillWorkingRing(progress: progress)
                }
            }
            .frame(width: scale.length(Layout.menuBarMarkColumnWidth))
            .accessibilityHidden(true)
    }

    /// Each agent's own glyph: no agent borrows another's mark.
    static func symbol(for agent: TerminalAgentKind) -> String {
        switch agent {
        case .claude: SymbolName.claudeSparkle
        case .codex: SymbolName.menuBarCodex
        }
    }
}
