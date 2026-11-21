import CoreKit
import Foundation

/// The fake session names its scripted agent process (step 52), as the real engines do through libproc.
extension FakeTerminalSession: AgentProcessReporting {
    func agentProcess() async -> AgentProcessIdentity? {
        agentProcessCount += 1
        return agentProcessResult
    }
}
