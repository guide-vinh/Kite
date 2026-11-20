import CoreKit
import Foundation

/// What the menu bar reads of one terminal tab that runs an AI agent now (`MenuBarSessionSource`, step 51). Plain
/// values, so the snapshot is built and tested without a terminal.
struct MenuBarTabFacts: Sendable, Equatable {
    let tabID: UUID
    /// The pill's title (`TerminalTab.displayTitle`).
    let title: String
    let agent: TerminalAgentKind
    let agentState: TerminalAgentState
    let bellMarked: Bool
    /// When `agentState` last changed (`TerminalTab.agentStateSince`).
    let stateSince: ContinuousClock.Instant?
    /// When a probe round first saw the agent (`TerminalTab.agentSeenSince`).
    let seenSince: ContinuousClock.Instant?
}
