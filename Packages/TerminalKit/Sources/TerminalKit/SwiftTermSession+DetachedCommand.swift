import CoreKit
import Darwin

/// Whether the foreground job runs a command outside its group (UPDATEWAIT), read like `foregroundActivity()`: the
/// shell pid and a close-on-exec duplicate of the pty master are taken here, on the main actor; the inspector reads
/// and closes the duplicate off the main actor.
extension SwiftTermSession: AgentCommandReporting {
    public func runsDetachedCommand() async -> Bool {
        guard case let .running(pid) = state, let master = terminalView.process?.childfd, master >= 0 else {
            return false
        }
        let duplicate = fcntl(master, F_DUPFD_CLOEXEC, 0)
        guard duplicate >= 0 else {
            logger.error("Could not duplicate the terminal descriptor; no detached command read")
            return false
        }
        return await foregroundInspector.runsDetachedCommand(shellPID: pid, terminalDescriptor: duplicate)
    }
}
