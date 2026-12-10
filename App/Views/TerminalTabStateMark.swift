import SwiftUI

/// A terminal tab's state mark (`TerminalPillMark`): a 7 pt `RunningIndicator` dot while the shell runs, the agent's
/// 11 pt glyph while Claude Code (the `ClaudeBadge` sparkle) or Codex (its code glyph) runs, a `stop.circle` once the
/// shell ended; with a quiet "working" ring around it while the program reports progress (`TerminalPillWorkingRing`,
/// step 50 A3; an overlay, so the tab keeps its width). Shared by the panel's pills and the editor strip's terminal
/// tabs (TERMTAB).
struct TerminalTabStateMark: View {
    let tab: TerminalTab
    /// The AI agent in the tab's foreground at the last probe round; `nil` when none.
    let agent: TerminalAgentKind?

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let pillMark = TerminalPillMark.resolve(
            hasExited: tab.hasExited, isRunning: tab.isRunning, agent: agent
        )
        let working = TerminalPillAgentMarks.working(state: tab.agentState, mark: pillMark)
        let bundle = LocalizedBundle.bundle(for: locale)
        if let label = TerminalPillAgentMarks.markLabel(
            mark: pillMark, working: working, bundle: bundle, locale: locale
        ) {
            stateMark(pillMark)
                .overlay {
                    if let working {
                        TerminalPillWorkingRing(
                            progress: working.progress,
                            size: pillMark == .running
                                ? Layout.terminalPillWorkingDotRingSize : Layout.terminalPillWorkingRingSize
                        )
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: label))
        }
    }

    @ViewBuilder private func stateMark(_ pillMark: TerminalPillMark) -> some View {
        switch pillMark {
        case .exited:
            Image(systemName: SymbolName.exited)
        case let .agent(agent):
            Image(systemName: agent.markSymbol)
                .uiFont(Typography.terminalPillClaude)
                .foregroundStyle(palette.agentMark(agent))
                .frame(width: TerminalPillMeasure.agentMarkWidth(agent, scale: scale))
        case .running:
            Circle()
                .fill(palette.runningIndicator)
                .frame(
                    width: scale.length(Layout.terminalPillDotSize),
                    height: scale.length(Layout.terminalPillDotSize)
                )
        case .none:
            EmptyView()
        }
    }
}
