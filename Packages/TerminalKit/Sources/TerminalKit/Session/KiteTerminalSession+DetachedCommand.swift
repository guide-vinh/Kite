import CoreKit

/// Whether the foreground job runs a command outside its group (UPDATEWAIT), read like `foregroundActivity()`:
/// `false` before the spawn returned, after `terminate()` and after the exit; otherwise the injected inspector reads
/// the PTY's foreground group and its children off the main actor.
extension KiteTerminalSession: AgentCommandReporting {
    public func runsDetachedCommand() async -> Bool {
        guard state == .running, let terminal else {
            return false
        }
        return await terminal.runsDetachedCommand(using: foregroundInspector)
    }
}
