/// The sections of the git panel, in display order.
enum GitSectionKind: Sendable, Equatable, CaseIterable {
    case conflicted
    case staged
    case unstaged
    case untracked

    /// The localized section title.
    var title: String {
        switch self {
        case .conflicted: String(localized: "git.section.conflicted", table: "Workspace")
        case .staged: String(localized: "git.section.staged", table: "Workspace")
        case .unstaged: String(localized: "git.section.unstaged", table: "Workspace")
        case .untracked: String(localized: "git.section.untracked", table: "Workspace")
        }
    }
}
