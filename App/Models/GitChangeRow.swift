import CoreKit
import Foundation

/// One file in a git panel section: its path (renames as `original → path`) and a localized status label.
struct GitChangeRow: Sendable, Equatable, Identifiable {
    /// Repository-relative path, exactly as git reported it.
    let path: String
    /// The text shown for the path.
    let displayPath: String
    let statusLabel: String

    var id: String {
        path
    }

    init(change: GitFileChange, section: GitSectionKind) {
        path = change.path
        if let original = change.originalPath {
            displayPath = String(format: String(localized: "git.rename", table: "Workspace"), original, change.path)
        } else {
            displayPath = change.path
        }
        statusLabel = switch section {
        case .conflicted: String(localized: "git.status.conflicted", table: "Workspace")
        case .staged: Self.label(for: change.indexStatus)
        case .unstaged: Self.label(for: change.worktreeStatus)
        case .untracked: String(localized: "git.status.untracked", table: "Workspace")
        }
    }

    static func label(for status: GitFileStatus) -> String {
        switch status {
        case .unmodified: String(localized: "git.status.unmodified", table: "Workspace")
        case .modified: String(localized: "git.status.modified", table: "Workspace")
        case .typeChanged: String(localized: "git.status.typeChanged", table: "Workspace")
        case .added: String(localized: "git.status.added", table: "Workspace")
        case .deleted: String(localized: "git.status.deleted", table: "Workspace")
        case .renamed: String(localized: "git.status.renamed", table: "Workspace")
        case .copied: String(localized: "git.status.copied", table: "Workspace")
        case .updatedButUnmerged: String(localized: "git.status.conflicted", table: "Workspace")
        case .untracked: String(localized: "git.status.untracked", table: "Workspace")
        case .ignored: String(localized: "git.status.ignored", table: "Workspace")
        }
    }
}
