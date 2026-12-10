import Foundation

/// The live Supervisor tabs for the Coordinator dashboard (HUBV2), from the sessions board's facts (the menu bar's
/// source): a project's Supervisor is the agent tab started under its `session name` (`claude --name`), in any open
/// project; else, in the open project at its folder, an agent tab whose shown name is the session name. Pure
/// (`HubDashboardMergeTests`).
struct HubLiveSessions: Sendable, Equatable {
    struct Session: Sendable, Equatable {
        let target: TerminalNotificationTarget
        let state: MenuBarSessionState
        /// The HEAD of the project the tab runs in.
        let branch: String?
    }

    private let projects: [MenuBarProjectFacts]
    private let rows: [MenuBarSessionRow]

    static let none = HubLiveSessions(projects: [], moment: MenuBarMoment(instant: .now, date: .distantPast))

    init(projects: [MenuBarProjectFacts], moment: MenuBarMoment) {
        self.projects = projects
        rows = MenuBarSessionsSnapshot(projects: projects, moment: moment).rows
    }

    /// The live tab of `entry`'s Supervisor; `nil` when none runs.
    func session(for entry: HubProjectEntry) -> Session? {
        if let match = first(where: { _, tab, _ in tab.sessionName == entry.sessionName }) {
            return match
        }
        guard let folder = entry.folder?.standardizedFileURL else {
            return nil
        }
        return first { project, _, row in
            project.url.standardizedFileURL == folder && row.name == entry.sessionName
        }
    }

    private func first(
        where matches: (MenuBarProjectFacts, MenuBarTabFacts, MenuBarSessionRow) -> Bool
    ) -> Session? {
        for project in projects {
            for tab in project.agentTabs where !tab.isCoordinator && tab.sessionName != CoordinatorHub.sessionName {
                guard let row = rows.first(where: { $0.tabID == tab.tabID }), matches(project, tab, row) else {
                    continue
                }
                return Session(target: row.target, state: row.state, branch: project.branch)
            }
        }
        return nil
    }
}
