import Foundation

public extension TerminalForegroundActivity {
    /// The AI agent CLI of the foreground job, by the one rule the terminal pills, the rail and Shift-Return
    /// (CODEXNL) share: TerminalKit's path rule (`includesClaude`, `includesCodex`), or a process whose name is the
    /// CLI's command (`AgentToolKind.command`), ignoring case. Claude Code wins when both run; `nil` when idle or
    /// when neither runs.
    var agent: AgentToolKind? {
        guard case let .running(processNames, includesClaude, includesCodex) = self else {
            return nil
        }
        let named = { (kind: AgentToolKind) in
            processNames.contains { $0.caseInsensitiveCompare(kind.command) == .orderedSame }
        }
        if includesClaude || named(.claude) {
            return .claude
        }
        if includesCodex || named(.codex) {
            return .codex
        }
        return nil
    }
}
