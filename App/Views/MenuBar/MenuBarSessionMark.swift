import SwiftUI

/// A session row's leading mark (step 51), the terminal pill's: the agent's glyph (`TerminalAgentKind.markSymbol`
/// in `Palette.agentMark`: Claude Code's sparkle, Codex's own neutral code glyph, POL1), with the quiet "working" ring
/// around it while the agent works (`TerminalPillWorkingRing`: the percentage when known, else the turning arc).
/// Hidden from VoiceOver: the row's label says the agent and the state.
struct MenuBarSessionMark: View {
    let state: MenuBarSessionState
    let agent: TerminalAgentKind
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Image(systemName: agent.markSymbol)
            .uiFont(agent == .codex ? Typography.menuBarCodexMark : Typography.terminalPillClaude)
            .foregroundStyle(palette.agentMark(agent))
            .overlay {
                if case let .working(progress) = state {
                    TerminalPillWorkingRing(progress: progress, size: Layout.menuBarMarkRingSize)
                }
            }
            .frame(width: scale.length(Layout.menuBarMarkColumnWidth))
            .accessibilityHidden(true)
    }
}
