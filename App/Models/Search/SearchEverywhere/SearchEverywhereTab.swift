import Foundation

/// The tabs of Search Everywhere's card, in tab-bar order: everything, the project's files (Go to File), the main
/// menu's actions (Find Action) and the Settings entries.
enum SearchEverywhereTab: CaseIterable, Hashable, Sendable {
    case all
    case files
    case actions
    case settings

    /// The tab `delta` steps along the bar (Tab: +1, ⇧Tab: -1), wrapping around at either end.
    func moved(by delta: Int) -> SearchEverywhereTab {
        let tabs = Self.allCases
        let index = tabs.firstIndex(of: self) ?? 0
        let count = tabs.count
        return tabs[((index + delta) % count + count) % count]
    }

    /// The tab's name in the tab bar and the All tab's section headers.
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .all: String(localized: "searchEverywhere.tab.all", table: "Search", bundle: bundle, locale: locale)
        case .files: String(localized: "searchEverywhere.tab.files", table: "Search", bundle: bundle, locale: locale)
        case .actions:
            String(localized: "searchEverywhere.tab.actions", table: "Search", bundle: bundle, locale: locale)
        case .settings:
            String(localized: "searchEverywhere.tab.settings", table: "Search", bundle: bundle, locale: locale)
        }
    }
}
