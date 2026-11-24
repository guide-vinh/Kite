import CoreKit

/// One poll round's result for a project (`ProjectRailActivityPoller`): its terminal status (badges) and the name of a
/// foreground job for the expanded row's second line ("main · node").
struct ProjectRailTerminalActivity: Sendable, Equatable {
    let status: ProjectTerminalStatus
    /// "claude" or "codex" while that agent runs (its resolved executable may be named after its version); otherwise
    /// the first process name of the first running session; `nil` when nothing runs or no name could be read.
    let foregroundProcess: String?

    static let idle = ProjectRailTerminalActivity(status: .idle, foregroundProcess: nil)

    init(status: ProjectTerminalStatus, foregroundProcess: String?) {
        self.status = status
        self.foregroundProcess = foregroundProcess
    }

    /// The activity of a project whose terminal sessions report `activities` (one per running session).
    init(activities: [TerminalForegroundActivity]) {
        let status = ProjectTerminalStatus(activities: activities)
        self.status = status
        if let agent = status.agent {
            foregroundProcess = agent.processName
            return
        }
        foregroundProcess = activities.lazy.compactMap { activity -> String? in
            guard case let .running(processNames, _, _) = activity else {
                return nil
            }
            return processNames.first
        }.first
    }
}
