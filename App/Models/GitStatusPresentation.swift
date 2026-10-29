import CoreKit
import Foundation

/// What the git panel shows for one repository status. Pure; built from `GitRepositoryStatus`.
struct GitStatusPresentation: Sendable, Equatable {
    /// Branch name, "Detached at <short oid>", or "<branch> — No commits yet".
    let headTitle: String
    /// Ahead/behind counts; `nil` when there is no upstream.
    let aheadBehind: GitAheadBehind?
    /// "Merge in progress" / "Rebase in progress", or `nil`.
    let operationNotice: String?
    /// Conflicted, Staged, Changes, Untracked; empty sections are left out.
    let sections: [GitChangeSection]
    /// Number of distinct changed paths (a file both staged and modified counts once).
    let changedFileCount: Int

    init(status: GitRepositoryStatus) {
        headTitle = Self.headTitle(for: status.status.branch?.head)
        aheadBehind = status.status.branch?.aheadBehind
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

    /// "↑ahead ↓behind", or `nil` without an upstream.
    var aheadBehindText: String? {
        aheadBehind.map {
            String(format: String(localized: "git.aheadBehind", table: "Workspace"), $0.ahead, $0.behind)
        }
    }

    private static func headTitle(for head: GitHead?) -> String {
        switch head {
        case let .branch(name, _):
            name
        case let .detached(oid):
            String(
                format: String(localized: "git.head.detached", table: "Workspace"),
                String(oid.prefix(Limits.shortObjectIDLength))
            )
        case let .unborn(name):
            String(format: String(localized: "git.head.unborn", table: "Workspace"), name)
        case nil:
            String(localized: "git.head.unknown", table: "Workspace")
        }
    }
}
