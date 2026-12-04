import CoreKit
import Foundation

/// The fake session tells whether its agent runs a command (UPDATEWAIT, scripted by `runsDetachedCommandResult`), as
/// the real engines do through libproc.
extension FakeTerminalSession: AgentCommandReporting {
    func runsDetachedCommand() async -> Bool {
        runsDetachedCommandResult
    }
}
