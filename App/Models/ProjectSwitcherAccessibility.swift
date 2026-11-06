import Foundation

/// What VoiceOver reads for a project quick switcher row (project switcher spec §7). `bundle` selects the string table
/// (a language's `.lproj` in tests); `shortcut` is the row's ⌥⌘N text, when it has one.
enum ProjectSwitcherAccessibility {
    private static let railTable = "ProjectRail"

    /// An open row's name; "«name», recent project, «~path»" or "«name», folder not found, «~path»" for the others.
    static func label(for row: ProjectSwitcherRow, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let (name, path) = (row.name, row.path)
        switch row.kind {
        case .open, .current:
            return name
        case .recent:
            return String(
                localized: "projectSwitcher.accessibility.recent \(name) \(path)", bundle: bundle, locale: locale
            )
        case .missing:
            return String(
                localized: "projectSwitcher.accessibility.missing \(name) \(path)", bundle: bundle, locale: locale
            )
        }
    }

    /// An open row's status as the rail reads it, then its key; empty for a recent row.
    static func value(
        for row: ProjectSwitcherRow,
        shortcut: String?,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        guard let item = row.openItem else {
            return ""
        }
        let status = ProjectRailAccessibility.value(
            for: item, isCurrent: row.kind == .current, bundle: bundle, locale: locale
        )
        let separator = String(
            localized: "projectRail.accessibility.separator", table: railTable, bundle: bundle, locale: locale
        )
        return [status, shortcut ?? ""].filter { !$0.isEmpty }.joined(separator: separator)
    }

    /// "Switches to this project", "Current project", "Opens this project"; nothing on a missing row.
    static func hint(for row: ProjectSwitcherRow, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch row.kind {
        case .open:
            String(localized: "projectRail.tile.hint", table: railTable, bundle: bundle, locale: locale)
        case .current:
            String(localized: "projectRail.popover.current", table: railTable, bundle: bundle, locale: locale)
        case .recent:
            String(localized: "projectSwitcher.accessibility.openHint", bundle: bundle, locale: locale)
        case .missing:
            ""
        }
    }
}
