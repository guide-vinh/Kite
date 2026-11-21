import Foundation

/// One project's AI sessions in the menu bar's panel (steps 51, 52): rows that need the user first, then tab order.
struct MenuBarSessionGroup: Sendable, Equatable, Identifiable {
    /// The project's canonical folder URL (`Project.url`).
    let projectURL: URL
    let projectName: String
    let rows: [MenuBarSessionRow]

    var id: URL {
        projectURL
    }

    /// `false` when the header would only repeat the row: one session whose name is the project's (Kite starts Claude
    /// Code with `--name <project folder>`), compared without case.
    var showsHeader: Bool {
        guard rows.count == 1, let row = rows.first else {
            return true
        }
        return row.name.caseInsensitiveCompare(projectName) != .orderedSame
    }

    /// Whether a row of the group needs the user (the group then sorts first).
    var needsUser: Bool {
        rows.contains { $0.state.needsUser }
    }
}
