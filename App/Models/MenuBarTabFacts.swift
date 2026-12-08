import CoreKit
import Foundation

/// What the menu bar reads of one terminal tab that runs an AI agent now (`MenuBarSessionSource`, steps 51, 52). Plain
/// values, so the snapshot is built and tested without a terminal.
struct MenuBarTabFacts: Sendable, Equatable {
    let tabID: UUID
    /// The session's title without the shell prefix (`TerminalTabDisplayTitle`), glyph included.
    let title: String
    /// The name the user gave the tab (Rename Tab); wins over the title.
    let customName: String?
    /// The name Kite started Claude Code with (`TerminalTab.claudeSessionName`): a glyph-only title's fallback.
    let sessionName: String?
    let agent: TerminalAgentKind
    let agentState: TerminalAgentState
    let bellMarked: Bool
    /// When `agentState` last changed (`TerminalTab.agentStateSince`).
    let stateSince: ContinuousClock.Instant?
    /// When the agent was first seen, or its process started (`TerminalTab.agentSeenSince`).
    let seenSince: ContinuousClock.Instant?
    /// The tab's last output (`TerminalTab.lastOutputAt`).
    let lastOutputAt: ContinuousClock.Instant?
    /// What the AI tool's own files say (`TerminalTab.agentFacts`, FR-TERM-89); `nil` when unknown.
    let facts: AgentSessionFacts?
    /// The agent's context over time (`TerminalTab.contextSamples`, G6); empty when none was sampled.
    let contextSamples: [AgentContextSample]

    /// Whether this is its project's coordinator tab (`TerminalTabsViewModel.coordinatorTab`): never a Supervisor.
    let isCoordinator: Bool

    init(
        tabID: UUID, title: String, customName: String? = nil, sessionName: String? = nil,
        agent: TerminalAgentKind, agentState: TerminalAgentState, bellMarked: Bool,
        stateSince: ContinuousClock.Instant?, seenSince: ContinuousClock.Instant?,
        lastOutputAt: ContinuousClock.Instant? = nil, facts: AgentSessionFacts? = nil,
        contextSamples: [AgentContextSample] = [], isCoordinator: Bool = false
    ) {
        self.tabID = tabID
        self.title = title
        self.customName = customName
        self.sessionName = sessionName
        self.agent = agent
        self.agentState = agentState
        self.bellMarked = bellMarked
        self.stateSince = stateSince
        self.seenSince = seenSince
        self.lastOutputAt = lastOutputAt
        self.facts = facts
        self.contextSamples = contextSamples
        self.isCoordinator = isCoordinator
    }
}
