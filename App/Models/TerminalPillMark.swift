/// The mark before a terminal pill's title (Floating Glass spec §7 "Claude session" / "Running job", §9 terminal pill;
/// round 3 item 5): the `stop.circle` once the shell ended; the agent's own glyph while an AI agent is the foreground
/// job (`TerminalAgentKind.markSymbol`: the 11 pt `sparkle` in `ClaudeBadge` for Claude Code, the code glyph for Codex,
/// POL2); the 7 pt `RunningIndicator` dot while the shell runs anything else (a Custom AI session's command too: Kite
/// knows no agent in it); nothing before it started. The sparkle keeps `ClaudeBadge` on the selected chip too, as the
/// rail's row glyph does (the white sparkle belongs to the rail's filled disc only); `Claude badge on chip (ChipFill)`
/// and `… on terminal panel` are guarded at 3:1. Pure (`TerminalPillMarkTests`).
enum TerminalPillMark: Sendable, Equatable {
    case none
    case running
    case agent(TerminalAgentKind)
    case exited

    /// Exited wins over an agent (a stale probe of a closed shell), an agent over running.
    static func resolve(hasExited: Bool, isRunning: Bool, agent: TerminalAgentKind?) -> TerminalPillMark {
        if hasExited {
            return .exited
        }
        guard isRunning else {
            return .none
        }
        return agent.map(TerminalPillMark.agent) ?? .running
    }
}
