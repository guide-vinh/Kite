import CoreKit
import Darwin

/// The agent process of the foreground group for the menu bar's AI sessions (step 52), read like
/// `foregroundActivity()`: the shell pid and a close-on-exec duplicate of the pty master are taken here, on the main
/// actor; the inspector reads and closes the duplicate off the main actor.
extension SwiftTermSession: AgentProcessReporting {
    public func agentProcess() async -> AgentProcessIdentity? {
        guard case let .running(pid) = state, let master = terminalView.process?.childfd, master >= 0 else {
            return nil
        }
        let duplicate = fcntl(master, F_DUPFD_CLOEXEC, 0)
        guard duplicate >= 0 else {
            logger.error("Could not duplicate the terminal descriptor; no agent process read")
            return nil
        }
        return await foregroundInspector.agentProcess(shellPID: pid, terminalDescriptor: duplicate)
    }
}
