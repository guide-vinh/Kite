import CoreKit
import Foundation

/// Which terminal pills show the agent sparkle (round 3 item 5; Codex too since step 50 A2). No probe of its own: the
/// project rail's poller (`ProjectRailActivityPoller`, through `WorkspaceRegistry.terminalActivities(for:)`) already
/// reads every running tab's foreground job each round (`busyTabs()`), and hands the result here. A tab counts as an
/// agent by the rail's rule (`TerminalAgentKind.detect`: the executable name `claude` or `codex`, or TerminalKit's
/// `includesClaude` / `includesCodex` path rule).
extension TerminalTabsViewModel {
    /// Records one probe round's busy tabs. Only a change is written, so an unchanged round redraws nothing. The first
    /// round that sees an agent in a tab stamps its `agentSeenSince` (step 51); a round without one clears it.
    func noteForegroundActivity(_ busy: [TerminalBusyTab]) {
        let claude = Set(busy.filter { Self.agent(of: $0) == .claude }.map(\.tabID))
        let codex = Set(busy.filter { Self.agent(of: $0) == .codex }.map(\.tabID))
        if claude != claudeTabIDs {
            claudeTabIDs = claude
        }
        if codex != codexTabIDs {
            codexTabIDs = codex
        }
        let now = agentHooks.clock()
        // G4: the agent each tab runs, for the next launch's Resume (`+Resume`); the record is written on a change.
        let recordChanged = tabs.reduce(false) { changed, tab in
            noteRunningAgent(agentKind(ofTab: tab.id), in: tab) || changed
        }
        if recordChanged {
            persistTabs()
        }
        for tab in tabs {
            guard claude.contains(tab.id) || codex.contains(tab.id) else {
                tab.agentSeenSince = nil
                continue
            }
            tab.isAwaitingAgent = false
            if tab.agentSeenSince == nil {
                tab.agentSeenSince = now
                // An agent the user started by hand: its baseline now, marked late (FR-GIT-21). A tab that has one
                // (New AI Session, an earlier agent) keeps it.
                startSessionBaseline(for: tab, afterStart: true)
            }
        }
    }

    /// Whether the tab `id` ran Claude Code at the last probe round.
    func isClaudeTab(_ id: UUID) -> Bool {
        claudeTabIDs.contains(id)
    }

    /// The agent the tab `id` ran at the last probe round; `nil` when none.
    func agentKind(ofTab id: UUID) -> TerminalAgentKind? {
        if claudeTabIDs.contains(id) {
            return .claude
        }
        return codexTabIDs.contains(id) ? .codex : nil
    }

    private static func agent(of tab: TerminalBusyTab) -> TerminalAgentKind? {
        TerminalAgentKind.detect(
            processNames: tab.processNames, includesClaude: tab.includesClaude, includesCodex: tab.includesCodex
        )
    }
}
