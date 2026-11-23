import CoreKit
import Foundation

/// One AI session of the menu bar's panel (steps 51, 52): a terminal tab that runs Claude Code or Codex now.
struct MenuBarSessionRow: Sendable, Equatable, Identifiable {
    /// The project's canonical folder URL (`Project.url`).
    let projectURL: URL
    let projectName: String
    /// The project's HEAD text ("main"); `nil` when not a repository.
    let branch: String?
    let tabID: UUID
    /// The tab's custom name, else its title without the agent's glyph (`AgentTitle`); a glyph-only title gives the
    /// session name, else the agent's name.
    let name: String
    let agent: TerminalAgentKind
    let state: MenuBarSessionState
    /// The row's time (`MenuBarSessionRules.since`); `nil` when nothing is known.
    let since: ContinuousClock.Instant?
    /// Context in use, from the tool's files (`MenuBarSessionRules.context`: no window when it is exceeded); `nil`
    /// when unknown.
    let context: AgentContextUsage?
    /// The model id of the last turn ("claude-opus-5-5"); `nil` when unknown.
    let model: String?
    /// The tool the agent runs now ("Bash"), only while it works; never its input (DECISIONS 2026-11-21, D2).
    let runningTool: String?

    var id: UUID {
        tabID
    }

    /// Where a click on the row goes (`TerminalNotificationRouter.open`).
    var target: TerminalNotificationTarget {
        TerminalNotificationTarget(project: projectURL, tab: tabID)
    }

    init(project: MenuBarProjectFacts, tab: MenuBarTabFacts, moment: MenuBarMoment) {
        let title = AgentTitle(title: tab.title, fallback: tab.sessionName ?? MenuBarSessionText.agentName(tab.agent))
        projectURL = project.url
        projectName = project.name
        branch = project.branch
        tabID = tab.tabID
        name = tab.customName ?? title.name
        agent = tab.agent
        state = MenuBarSessionRules.state(of: tab, glyph: title.glyph, now: moment.instant)
        since = MenuBarSessionRules.since(of: tab, moment: moment)
        context = MenuBarSessionRules.context(tab.facts?.context)
        model = tab.facts?.model
        runningTool = state.isWorking ? tab.facts?.currentTool : nil
    }
}
