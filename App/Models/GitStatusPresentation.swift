import CoreKit
import Foundation

/// What the git panel shows for one repository status. Pure; built from `GitRepositoryStatus`.
struct GitStatusPresentation: Sendable, Equatable {
    /// Where HEAD is (branch, detached, unborn, unknown).
    let head: GitHeadDisplay
    /// Ahead/behind counts; `nil` when there is no upstream.
    let aheadBehind: GitAheadBehind?
    /// The merge or rebase in progress (`.none` otherwise); picks the operation banner's glyph.
    let operation: GitOperation
    /// "Merge in progress" / "Rebase in progress", or `nil`.
    let operationNotice: String?
    /// Conflicted, Staged, Changes, Untracked; empty sections are left out.
    let sections: [GitChangeSection]
    /// Number of distinct changed paths (a file both staged and modified counts once).
    let changedFileCount: Int
    /// The repository's top-level folder; a row's absolute URL is this + its path.
    let repositoryRoot: URL

    init(status: GitRepositoryStatus) {
        repositoryRoot = status.root
        head = GitHeadDisplay(head: status.status.branch?.head)
        aheadBehind = status.status.branch?.aheadBehind
        operation = status.operation
        operationNotice = switch status.operation {
        case .none: nil
        case .merging: String(localized: "git.operation.merging", table: "Workspace")
        case .rebasing: String(localized: "git.operation.rebasing", table: "Workspace")
        }
        let groups: [(GitSectionKind, [GitFileChange])] = [
            (.conflicted, status.status.conflicted),
            (.staged, status.status.staged),
            (.unstaged, status.status.unstaged),
            (.untracked, status.status.untracked),
        ]
        sections = groups.compactMap { kind, changes in
            changes.isEmpty ? nil : GitChangeSection(
                kind: kind,
                rows: changes.map { GitChangeRow(change: $0, section: kind) }
            )
        }
        changedFileCount = Set(sections.flatMap { $0.rows.map(\.path) }).count
    }

    /// No section to show.
    var isClean: Bool {
        sections.isEmpty
    }

    /// Branch name, "Detached at <short oid>", "<branch> — No commits yet" or "Unknown branch".
    var headTitle: String {
        head.title()
    }

    /// "↑ahead ↓behind", or `nil` without an upstream.
    var aheadBehindText: String? {
        aheadBehind.map { AheadBehindText.text($0) }
    }
}
