import CoreKit
import Foundation

/// What the git panel shows for one repository status. Pure; built from `GitRepositoryStatus`.
struct GitStatusPresentation: Sendable, Equatable {
    /// Where HEAD is (branch, detached, unborn, unknown).
    let head: GitHeadDisplay
    /// Ahead/behind counts; `nil` when there is no upstream.
    let aheadBehind: GitAheadBehind?
    /// The merge or rebase in progress (`.none` otherwise).
    let operation: GitOperation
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

    /// What the panel lists: `sections`, with an empty Staged section ("Nothing staged") unless the tree is clean.
    var panelSections: [GitChangeSection] {
        guard !isClean, !sections.contains(where: { $0.kind == .staged }) else {
            return sections
        }
        let index = sections.firstIndex { $0.kind != .conflicted } ?? sections.endIndex
        var panel = sections
        panel.insert(GitChangeSection(kind: .staged, rows: []), at: index)
        return panel
    }

    /// The navigator badge (git spec line 75): every row, so a file both staged and modified counts twice.
    var rowCount: Int {
        sections.reduce(0) { $0 + $1.rows.count }
    }

    /// The rows of `kind`; empty when the section is not listed.
    func rows(in kind: GitSectionKind) -> [GitChangeRow] {
        sections.first { $0.kind == kind }?.rows ?? []
    }
}
