/// The title a pill or editor chip shows next to its state mark (audit 0.1.10 D8): while the mark is the agent's own
/// (Claude's sparkle), Claude's "✳" at the start of its session title would show a second sparkle, so it is left out.
/// A custom name is shown as typed. The tooltip and VoiceOver keep the full session title.
extension TerminalTab {
    func pillTitle(mark: TerminalPillMark) -> String {
        guard customName == nil, case .agent = mark else { return displayTitle }
        return TerminalTabDisplayTitle.droppingAgentTitleMark(displayTitle)
    }

    func pillTitle(agent: TerminalAgentKind?) -> String {
        pillTitle(mark: TerminalPillMark.resolve(hasExited: hasExited, isRunning: isRunning, agent: agent))
    }
}
