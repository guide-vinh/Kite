import Foundation

/// The menu bar's AI sessions at one moment (steps 51, 52): one group per open project that runs an agent; inside, the
/// agent tabs. A project without one has no group. **Order:** the rows that need the user (Needs you, Error) come
/// first, inside a group and across groups (the groups with such a row first); otherwise rail order and tab order are
/// kept. Pure: built from the source's facts.
struct MenuBarSessionsSnapshot: Sendable, Equatable {
    let groups: [MenuBarSessionGroup]

    static let empty = MenuBarSessionsSnapshot(groups: [])

    init(groups: [MenuBarSessionGroup]) {
        self.groups = groups
    }

    init(projects: [MenuBarProjectFacts], moment: MenuBarMoment) {
        let groups = projects.compactMap { project -> MenuBarSessionGroup? in
            guard !project.agentTabs.isEmpty else {
                return nil
            }
            let rows = project.agentTabs.map { MenuBarSessionRow(project: project, tab: $0, moment: moment) }
            return MenuBarSessionGroup(
                projectURL: project.url, projectName: project.name, rows: Self.needingFirst(rows, by: \.state.needsUser)
            )
        }
        self.groups = Self.needingFirst(groups, by: \.needsUser)
    }

    var rows: [MenuBarSessionRow] {
        groups.flatMap(\.rows)
    }

    /// How many group headers the list shows (the list's height).
    var headerCount: Int {
        groups.count(where: \.showsHeader)
    }

    /// Whether the group at `index` gets a divider in place of its header: it has none and follows another group.
    func showsDivider(at index: Int) -> Bool {
        index > 0 && groups.indices.contains(index) && !groups[index].showsHeader
    }

    /// How many dividers the list shows (the list's height).
    var dividerCount: Int {
        groups.indices.count(where: showsDivider(at:))
    }

    var isEmpty: Bool {
        groups.isEmpty
    }

    /// How many sessions need the user, Error included (the icon's VoiceOver label).
    var needsYouCount: Int {
        rows.count(where: \.state.needsUser)
    }

    var iconState: MenuBarIconState {
        MenuBarIconState(states: rows.map(\.state))
    }

    /// A stable partition: the elements for which `needs` holds first, each part in its order.
    private static func needingFirst<Element>(_ elements: [Element], by needs: (Element) -> Bool) -> [Element] {
        elements.filter(needs) + elements.filter { !needs($0) }
    }
}
