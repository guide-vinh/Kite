import Foundation

/// One AI session of the menu bar's popover (step 51): a terminal tab that runs Claude Code or Codex now.
struct MenuBarSessionRow: Sendable, Equatable, Identifiable {
    /// The project's canonical folder URL (`Project.url`).
    let projectURL: URL
    let projectName: String
    let tabID: UUID
    /// The pill's title (`TerminalTab.displayTitle`; Claude Code puts its task there).
    let title: String
    let agent: TerminalAgentKind
    let state: MenuBarSessionState
    /// Since when the current state lasts: the last state change, or (before any, or when the change predates the
    /// agent) the probe round that first saw the agent; `nil` when neither is known.
    let since: ContinuousClock.Instant?

    var id: UUID {
        tabID
    }

    /// Where a click on the row goes (`TerminalNotificationRouter.open`).
    var target: TerminalNotificationTarget {
        TerminalNotificationTarget(project: projectURL, tab: tabID)
    }

    init(project: MenuBarProjectFacts, tab: MenuBarTabFacts) {
        projectURL = project.url
        projectName = project.name
        tabID = tab.tabID
        title = tab.title
        agent = tab.agent
        state = MenuBarSessionState(agentState: tab.agentState, bellMarked: tab.bellMarked)
        since = Self.since(state: tab.stateSince, seen: tab.seenSince)
    }

    /// The later of the two: a state change from before the agent ran (an earlier program in the tab) does not count.
    private static func since(
        state: ContinuousClock.Instant?, seen: ContinuousClock.Instant?
    ) -> ContinuousClock.Instant? {
        guard let state, let seen else {
            return state ?? seen
        }
        return max(state, seen)
    }
}
