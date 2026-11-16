import TerminalCore

extension TerminalHostChanges {
    /// Folds `later` (taken after `self`) into `self`, keeping TerminalCore's rules for one take: the last title
    /// change wins (a new title undoes an earlier clear, a clear undoes an earlier title), directory changes and
    /// bells add up, the last allowed clipboard write wins, and the shell integration and agent payloads keep their
    /// order within their caps.
    mutating func merge(_ later: TerminalHostChanges) {
        if let title = later.title {
            self.title = title
            titleCleared = false
        } else if later.titleCleared {
            title = nil
            titleCleared = true
        }
        workingDirectoryChanged = workingDirectoryChanged || later.workingDirectoryChanged
        bellCount += later.bellCount
        if let write = later.clipboardWrite {
            clipboardWrite = write
        }
        let room = max(TerminalLimits.maxPendingShellIntegrationPayloads - shellIntegrationPayloads.count, 0)
        shellIntegrationPayloads += later.shellIntegrationPayloads.prefix(room)
        let agentRoom = max(TerminalLimits.maxPendingAgentPayloads - agentPayloads.count, 0)
        agentPayloads += later.agentPayloads.prefix(agentRoom)
    }
}
