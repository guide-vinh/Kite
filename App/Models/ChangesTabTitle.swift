import Foundation

/// Title of the sidebar's "Changes" segment: "Changes (9)" when there are changed files, "Changes" otherwise
/// (no repository, no status yet, or a clean tree).
enum ChangesTabTitle {
    /// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the count.
    static func text(count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard count > 0 else {
            return String(localized: "sidebar.tab.changes", table: "Workspace", bundle: bundle, locale: locale)
        }
        let formatted = CountFormatting.text(count, locale: locale)
        return String(
            localized: "sidebar.tab.changes.count",
            defaultValue: "Changes (\(formatted))",
            table: "Workspace",
            bundle: bundle,
            locale: locale
        )
    }
}
