import CoreKit
import Foundation

/// The status a change row shows as its badge (M A D R C T U !). Pure; built from a `GitFileChange` and its section.
enum GitChangeStatus: Sendable, Equatable, CaseIterable {
    case modified
    case added
    case deleted
    case renamed
    case copied
    case typeChanged
    case untracked
    case conflicted

    /// The status of `change` as listed in `section` (staged rows use the index side, unstaged rows the worktree).
    init(change: GitFileChange, section: GitSectionKind) {
        switch section {
        case .conflicted: self = .conflicted
        case .staged: self.init(fileStatus: change.indexStatus)
        case .unstaged: self.init(fileStatus: change.worktreeStatus)
        case .untracked: self = .untracked
        }
    }

    /// Maps one side of a status entry. `unmodified` and `ignored` never reach a change section (the parser leaves
    /// such sides out), so they fall back to `modified` rather than inventing a badge.
    init(fileStatus: GitFileStatus) {
        switch fileStatus {
        case .modified, .unmodified, .ignored: self = .modified
        case .added: self = .added
        case .deleted: self = .deleted
        case .renamed: self = .renamed
        case .copied: self = .copied
        case .typeChanged: self = .typeChanged
        case .untracked: self = .untracked
        case .updatedButUnmerged: self = .conflicted
        }
    }

    /// The one-character badge text (git's status letter; "!" for a conflict).
    var badgeLetter: String {
        switch self {
        case .modified: String(localized: "git.badge.modified", table: "Workspace")
        case .added: String(localized: "git.badge.added", table: "Workspace")
        case .deleted: String(localized: "git.badge.deleted", table: "Workspace")
        case .renamed: String(localized: "git.badge.renamed", table: "Workspace")
        case .copied: String(localized: "git.badge.copied", table: "Workspace")
        case .typeChanged: String(localized: "git.badge.typeChanged", table: "Workspace")
        case .untracked: String(localized: "git.badge.untracked", table: "Workspace")
        case .conflicted: String(localized: "git.badge.conflicted", table: "Workspace")
        }
    }

    /// The spoken / tooltip name of the status ("Modified", …).
    var label: String {
        switch self {
        case .modified: String(localized: "git.status.modified", table: "Workspace")
        case .added: String(localized: "git.status.added", table: "Workspace")
        case .deleted: String(localized: "git.status.deleted", table: "Workspace")
        case .renamed: String(localized: "git.status.renamed", table: "Workspace")
        case .copied: String(localized: "git.status.copied", table: "Workspace")
        case .typeChanged: String(localized: "git.status.typeChanged", table: "Workspace")
        case .untracked: String(localized: "git.status.untracked", table: "Workspace")
        case .conflicted: String(localized: "git.status.conflicted", table: "Workspace")
        }
    }

    /// The asset color behind the badge letter.
    var badgeBackgroundAsset: ColorAssetName {
        switch self {
        case .modified: .sunFill // Kite Sky: Modified uses the sun amber pair.
        case .added: .statusAddedBadge
        case .deleted: .statusDeletedBadge
        case .renamed: .statusRenamedBadge
        case .copied: .statusCopiedBadge
        case .typeChanged: .statusTypeChangedBadge
        case .untracked: .statusUntrackedBadge
        case .conflicted: .statusConflictedBadge
        }
    }

    /// The asset color of the badge letter.
    var badgeTextAsset: ColorAssetName {
        switch self {
        case .modified: .sunText
        case .added: .statusAddedText
        case .deleted: .statusDeletedText
        case .renamed: .statusRenamedText
        case .copied: .statusCopiedText
        case .typeChanged: .statusTypeChangedText
        case .untracked: .statusUntrackedText
        case .conflicted: .statusConflictedText
        }
    }
}
