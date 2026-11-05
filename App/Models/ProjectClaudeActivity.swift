/// Whether a Claude Code session runs in one of a project's terminals (the rail's top-right badge).
///
/// There is no "waiting for your answer" state: Kite has no signal for it yet (it would need the terminal's BEL / OSC
/// notifications surfaced through CoreKit's `TerminalSession`), so the rail never shows a bell.
enum ProjectClaudeActivity: Sendable, Equatable {
    case none
    case running
}
