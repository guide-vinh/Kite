import Foundation

/// What can be done to a Changes row (git spec §4, brief 29B round 2 requirement 8).
enum GitChangeRowAction: Sendable, Equatable, CaseIterable, Identifiable {
    case stage
    case unstage
    case discard
    case markResolved

    var id: Self {
        self
    }

    /// The actions of a row in `section`, in the order the row shows them. A staged row has no Discard (`git restore
    /// --worktree` would not touch what it shows), a conflicted row has only Mark resolved, a submodule has no Discard.
    static func actions(section: GitSectionKind, isSubmodule: Bool) -> [GitChangeRowAction] {
        switch section {
        case .conflicted: [.markResolved]
        case .staged: [.unstage]
        case .unstaged: isSubmodule ? [.stage] : [.discard, .stage]
        case .untracked: [.discard, .stage]
        }
    }

    /// The row button's tooltip and the context menu item, in `locale`'s language (the view's `\.locale`).
    func title(locale: Locale) -> String {
        title(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    func title(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .stage: String(localized: "git.changes.stage", table: "Git", bundle: bundle, locale: locale)
        case .unstage: String(localized: "git.changes.unstage", table: "Git", bundle: bundle, locale: locale)
        case .discard: String(localized: "git.changes.discard", table: "Git", bundle: bundle, locale: locale)
        case .markResolved: String(localized: "git.changes.markResolved", table: "Git", bundle: bundle, locale: locale)
        }
    }

    /// The row button's glyph (git spec §12).
    var symbol: String {
        switch self {
        case .stage: SymbolName.changeStage
        case .unstage: SymbolName.changeUnstage
        case .discard: SymbolName.changeDiscard
        case .markResolved: SymbolName.changeMarkResolved
        }
    }

    /// Stage and Unstage are in `AccentColor`; Discard and Mark resolved in `SecondaryLabel` (git spec §4, G07).
    var isAccented: Bool {
        self == .stage || self == .unstage
    }
}
