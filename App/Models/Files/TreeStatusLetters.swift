import Foundation

/// The file tree's trailing status letters (round 3 item 6): each changed file's `GitChangeStatus`, from the git status
/// the workspace already shows in its Changes list (no extra git call). A file listed in two sections shows one
/// letter, by priority: conflicted, then the working tree's change (Changes), then the index's (Staged), then
/// untracked. Folders get no letter. Pure (`TreeStatusLettersTests`).
struct TreeStatusLetters: Sendable, Equatable {
    /// The status per file, keyed by its standardized absolute path.
    private let statuses: [String: GitChangeStatus]

    /// No letters (no status yet, not a repository, git unavailable).
    static let none = TreeStatusLetters(statuses: [:])

    private init(statuses: [String: GitChangeStatus]) {
        self.statuses = statuses
    }

    /// The letters of the last good status in `state`; none without one.
    init(state: GitPanelState) {
        guard case let .ready(presentation) = state else {
            self = .none
            return
        }
        var statuses: [String: GitChangeStatus] = [:]
        for kind in Self.priority {
            for section in presentation.sections where section.kind == kind {
                for row in section.rows {
                    let key = Self.key(row.url(in: presentation.repositoryRoot))
                    if statuses[key] == nil {
                        statuses[key] = row.status
                    }
                }
            }
        }
        self.init(statuses: statuses)
    }

    /// The letter of the tree item at `url`, or `nil` (a folder, or an unchanged file).
    func status(for url: URL, isDirectory: Bool) -> GitChangeStatus? {
        isDirectory ? nil : statuses[Self.key(url)]
    }

    private static let priority: [GitSectionKind] = [.conflicted, .unstaged, .staged, .untracked]

    private static func key(_ url: URL) -> String {
        url.standardizedFileURL.path(percentEncoded: false)
    }
}
