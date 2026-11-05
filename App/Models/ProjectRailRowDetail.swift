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
        let lead = item.branch ?? Project(url: item.url).displayPath(home: home)
        let trail: String? = if item.isDirty {
            String(
                localized: "projectRail.row.changed", defaultValue: "\(item.changedFileCount) changed",
                table: table, bundle: bundle, locale: locale
            )
        } else {
            item.foregroundProcess
        }
        guard let trail else {
            return lead
        }
        let separator = String(localized: "projectRail.row.separator", table: table, bundle: bundle, locale: locale)
        return lead + separator + trail
    }
}
