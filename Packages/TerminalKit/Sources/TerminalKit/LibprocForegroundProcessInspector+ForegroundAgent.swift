import CoreKit
import Darwin

extension LibprocForegroundProcessInspector {
    /// The agent CLI of the foreground group of `terminalDescriptor` (which the caller keeps open), read at once for a
    /// key whose bytes depend on it (Shift-Return, CODEXNL). Only `tcgetpgrp` and libproc, which never block (no
    /// shell-out, no file read), so the main actor may call it, as it does `PseudoTerminal.foregroundOwner`. `nil`
    /// for the shell's own group or one that cannot be read; the agent by `TerminalForegroundActivity.agent`, the
    /// pills' rule.
    static func foregroundAgent(shellPID: pid_t, terminalDescriptor: Int32) -> AgentToolKind? {
        let group = tcgetpgrp(terminalDescriptor)
        guard group > 0, group != shellPID else {
            return nil
        }
        let members = processes(inGroup: group)
        let activity = TerminalForegroundActivity.running(
            processNames: members.names, includesClaude: members.includesClaude, includesCodex: members.includesCodex
        )
        return activity.agent
    }
}
