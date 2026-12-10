import CoreKit
import Foundation

/// Which AI session a context series belongs to (G6): the terminal session and the agent process in it (pid and start
/// time, `AgentProcessIdentity`). A restarted shell, a new agent, or a session resumed after a relaunch (G4: a new
/// process) gives a new key, so its series starts over.
struct AgentContextSeriesKey: Sendable, Hashable {
    let terminalSessionID: UUID
    let agentPID: Int32
    let agentStartedAt: Date

    init(terminalSessionID: UUID, process: AgentProcessIdentity) {
        self.terminalSessionID = terminalSessionID
        agentPID = process.pid
        agentStartedAt = process.startedAt
    }
}
