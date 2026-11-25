import Foundation

/// The expanded row's second line (render 03): the branch, then " · 12 changed" when the project has uncommitted
/// changes, otherwise " · <foreground job>" while a terminal job runs ("main · node"). Without a repository (or before
/// the first git status) the branch's place takes the `~`-abbreviated path the popover shows under the name.
/// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the count; `home` is the folder
/// abbreviated to `~`.
enum ProjectRailRowDetail {
    private static let table = "ProjectRail"

    static func text(
        for item: ProjectRailItem,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        joined(
            item.branch ?? Project(url: item.url).displayPath(home: home), trail(of: item, bundle, locale), bundle,
            locale
        )
    }

    /// "12 changed" or the terminal job; `nil` when neither applies.
    private static func trail(of item: ProjectRailItem, _ bundle: Bundle, _ locale: Locale) -> String? {
        if item.isDirty {
            return String(
                localized: "projectRail.row.changed", defaultValue: "\(item.changedFileCount) changed",
                table: table, bundle: bundle, locale: locale
            )
        }
        return item.foregroundProcess
    }

    private static func joined(_ lead: String, _ trail: String?, _ bundle: Bundle, _ locale: Locale) -> String {
        guard let trail else {
            return lead
        }
        let separator = String(localized: "projectRail.row.separator", table: table, bundle: bundle, locale: locale)
        return lead + separator + trail
    }

    /// G5-C: a linked worktree's row name, "harbor · ai-session-1" (main repository · branch).
    static func worktreeName(
        _ worktree: ProjectRailEntry.Worktree, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        joined(worktree.mainName, worktree.branch, bundle, locale)
    }

    /// G5-C: a linked worktree's second line: "worktree", then " · 2 changed" or " · <job>" as `text(for:)` adds.
    static func worktreeText(for item: ProjectRailItem, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let lead = String(localized: "projectRail.row.worktree", table: table, bundle: bundle, locale: locale)
        return joined(lead, trail(of: item, bundle, locale), bundle, locale)
    }
}
