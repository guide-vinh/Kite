import Foundation

/// The sections of the git panel, in display order.
enum GitSectionKind: Sendable, Equatable, CaseIterable {
    case conflicted
    case staged
    case unstaged
    case untracked

    /// The section title in `locale`'s language (the view's `\.locale`, not the process's).
    func title(locale: Locale) -> String {
        title(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    func title(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .conflicted:
            String(localized: "git.section.conflicted", table: "Workspace", bundle: bundle, locale: locale)
        case .staged: String(localized: "git.section.staged", table: "Workspace", bundle: bundle, locale: locale)
        case .unstaged: String(localized: "git.section.unstaged", table: "Workspace", bundle: bundle, locale: locale)
        case .untracked: String(localized: "git.section.untracked", table: "Workspace", bundle: bundle, locale: locale)
        }
    }
}
