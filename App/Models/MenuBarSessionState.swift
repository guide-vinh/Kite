import CoreKit

/// What one AI session row of the menu bar says of its tab (steps 51, 52): the state chip. Which source decides is
/// `MenuBarSessionRules.state(of:now:)`.
enum MenuBarSessionState: Sendable, Equatable {
    /// The agent works; `progress` is its last OSC 9;4 percentage, `nil` when unknown.
    case working(progress: Int?)
    /// The agent waits for the user; `reason` from the tool's own files, `nil` when only Kite saw it (a bell, a
    /// notification).
    case needsYou(reason: AgentWaitReason?)
    case idle
    /// The last turn ended with an API error (the tool's files).
    case error

    var isWorking: Bool {
        if case .working = self {
            return true
        }
        return false
    }

    /// Needs you or Error: the row sorts first and the icon shows attention.
    var needsUser: Bool {
        switch self {
        case .needsYou, .error: true
        case .working, .idle: false
        }
    }
}
