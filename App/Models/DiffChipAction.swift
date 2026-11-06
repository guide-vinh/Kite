/// The chip at the header's trailing end: the file's next step on this side.
enum DiffChipAction: Sendable, Equatable {
    case stage
    case unstage
    case markResolved

    init(side: DiffTabSide) {
        switch side {
        case .unstaged, .untracked: self = .stage
        case .staged: self = .unstage
        case .conflicted: self = .markResolved
        }
    }

    /// The sections the file is in once the action worked.
    var targetSections: Set<GitSectionKind> {
        switch self {
        case .stage, .markResolved: [.staged]
        case .unstage: [.unstaged, .untracked]
        }
    }
}
