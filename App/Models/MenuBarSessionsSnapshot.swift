import Foundation

/// The menu bar's AI sessions at one moment (step 51): one group per open project that runs an agent, in rail order;
/// inside, the agent tabs in tab order. A project without one has no group. Pure: built from the source's facts.
struct MenuBarSessionsSnapshot: Sendable, Equatable {
    let groups: [MenuBarSessionGroup]

    static let empty = MenuBarSessionsSnapshot(groups: [])

    init(groups: [MenuBarSessionGroup]) {
        self.groups = groups
    }

    init(projects: [MenuBarProjectFacts]) {
        groups = projects.compactMap { project in
            guard !project.agentTabs.isEmpty else {
                return nil
            }
            let rows = project.agentTabs.map { MenuBarSessionRow(project: project, tab: $0) }
            return MenuBarSessionGroup(projectURL: project.url, projectName: project.name, rows: rows)
        }
    }

    var rows: [MenuBarSessionRow] {
        groups.flatMap(\.rows)
    }

    var isEmpty: Bool {
        groups.isEmpty
    }

    /// How many sessions need the user (the icon's VoiceOver label).
    var needsYouCount: Int {
        rows.count(where: { $0.state == .needsYou })
    }

    var iconState: MenuBarIconState {
        MenuBarIconState(states: rows.map(\.state))
    }
}
