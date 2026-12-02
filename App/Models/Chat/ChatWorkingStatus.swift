import CoreKit

/// The live footer under the list while the agent works (CHATVIEW, design §5): "Working · <tool>", from the tab's
/// agent facts. Pure.
struct ChatWorkingStatus: Equatable, Sendable {
    let tool: String?

    /// The footer for `facts`, nil unless the agent is working.
    init?(_ facts: AgentSessionFacts?) {
        guard let facts, facts.status == .working else {
            return nil
        }
        tool = facts.currentTool
    }
}
