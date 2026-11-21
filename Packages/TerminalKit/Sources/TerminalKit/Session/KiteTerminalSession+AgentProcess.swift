import CoreKit

/// The agent process of the foreground group for the menu bar's AI sessions (step 52), read like
/// `foregroundActivity()`: `nil` before the spawn returned, after `terminate()` and after the exit; otherwise the
/// injected inspector reads the PTY's foreground group off the main actor.
extension KiteTerminalSession: AgentProcessReporting {
    public func agentProcess() async -> AgentProcessIdentity? {
        guard state == .running, let terminal else {
            return nil
        }
        return await terminal.agentProcess(using: foregroundInspector)
    }
}
