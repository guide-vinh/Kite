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

    /// The spoken / tooltip name of the status ("Modified", …), in `locale`'s language (the view's `\.locale`).
    func label(locale: Locale) -> String {
        let bundle = LocalizedBundle.bundle(for: locale)
        return switch self {
        case .modified: String(localized: "git.status.modified", table: "Workspace", bundle: bundle, locale: locale)
        case .added: String(localized: "git.status.added", table: "Workspace", bundle: bundle, locale: locale)
        case .deleted: String(localized: "git.status.deleted", table: "Workspace", bundle: bundle, locale: locale)
        case .renamed: String(localized: "git.status.renamed", table: "Workspace", bundle: bundle, locale: locale)
        case .copied: String(localized: "git.status.copied", table: "Workspace", bundle: bundle, locale: locale)
        case .typeChanged:
            String(localized: "git.status.typeChanged", table: "Workspace", bundle: bundle, locale: locale)
        case .untracked: String(localized: "git.status.untracked", table: "Workspace", bundle: bundle, locale: locale)
        case .conflicted: String(localized: "git.status.conflicted", table: "Workspace", bundle: bundle, locale: locale)
        }
    }

    /// The plate behind the letter, or `nil`: the letters sit bare on the glass (Floating Glass spec §9), except a
    /// conflict, which keeps its white letter on the `StatusConflictedBadge` plate.
    var letterPlateAsset: ColorAssetName? {
        self == .conflicted ? .statusConflictedBadge : nil
    }

    /// The asset color of the badge letter.
    var badgeTextAsset: ColorAssetName {
        switch self {
        case .modified: .statusModifiedText // Spec §15 Q5.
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
