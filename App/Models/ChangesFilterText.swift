import Foundation

/// The Changes panel's filter titles and the "Against <base>" list's texts (G2, G5-C), from the `Git` table. Pure;
/// `bundle` selects the language (a `.lproj` in tests).
enum ChangesFilterText {
    private static let table = "Git"

    /// "All changes", "This session", "Against main".
    static func title(
        _ filter: ChangesFilter, baseBranch: String, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        switch filter {
        case .all:
            String(localized: "git.session.filter.all", table: table, bundle: bundle, locale: locale)
        case .session:
            String(localized: "git.session.filter.session", table: table, bundle: bundle, locale: locale)
        case .base:
            String(
                localized: "git.base.filter", defaultValue: "Against \(baseBranch)",
                table: table, bundle: bundle, locale: locale
            )
        }
    }

    /// The control's accessibility label ("Changes shown").
    static func label(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.session.filter.label", table: table, bundle: bundle, locale: locale)
    }

    static func loading(_ branch: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.base.loading", defaultValue: "Listing changes against \(branch)…",
            table: table, bundle: bundle, locale: locale
        )
    }

    static func emptyTitle(_ branch: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.base.empty.title", defaultValue: "No changes against \(branch)",
            table: table, bundle: bundle, locale: locale
        )
    }

    static func emptyMessage(_ branch: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.base.empty.message",
            defaultValue: "Commits and edits in this worktree that \(branch) doesn’t have appear here.",
            table: table, bundle: bundle, locale: locale
        )
    }

    static func failedTitle(_ branch: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.base.failed.title", defaultValue: "Can’t list the changes against \(branch)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// The notice over the list: the base and the merge base's short id.
    static func notice(branch: String, shortID: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.base.notice", defaultValue: "Compared with \(branch) at the merge base \(shortID)",
            table: table, bundle: bundle, locale: locale
        )
    }
}
