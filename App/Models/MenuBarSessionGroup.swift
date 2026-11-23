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

    /// The project's HEAD text ("main", "Detached at 1a2b3c4"), the same on every row; `nil` without a repository.
    var branch: String? {
        rows.first?.branch
    }

    /// The branch the header shows after the project name ("harbor · main"), once for the group (DECISIONS
    /// 2026-11-24); `nil` when the header is left out.
    var headerBranch: String? {
        showsHeader ? branch : nil
    }

    /// The branch a row shows at the end of its line 2: only in a group whose header is left out, which would
    /// otherwise lose it. Every row's VoiceOver label says the branch either way (`MenuBarRowAccessibility`).
    var rowBranch: String? {
        showsHeader ? nil : branch
    }

    /// Whether a row of the group needs the user (the group then sorts first).
    var needsUser: Bool {
        rows.contains { $0.state.needsUser }
    }
}
