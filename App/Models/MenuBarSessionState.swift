import CoreKit

/// What one AI session row of the menu bar says of its tab (step 51): from the tab's agent state
/// (`TerminalTab.agentState`, step 50 A3) and its bell mark. A bell mark counts as "needs you", the pill's rule
/// (`TerminalPillAgentMarks.showsAttentionMark`).
enum MenuBarSessionState: Sendable, Equatable {
    /// The agent reports that it works; `progress` is its last percentage, `nil` when unknown.
    case working(progress: Int?)
    case needsYou
    case idle

    var isWorking: Bool {
        if case .working = self {
            return true
        }
        return false
    }

    init(agentState: TerminalAgentState, bellMarked: Bool) {
        if TerminalPillAgentMarks.showsAttentionMark(bellMarked: bellMarked, state: agentState) {
            self = .needsYou
            return
        }
        switch agentState {
        case let .working(progress): self = .working(progress: progress)
        case .idle, .needsAttention: self = .idle
        }
    }
}
