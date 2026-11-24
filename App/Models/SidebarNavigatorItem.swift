import Foundation

/// The sidebar navigator's chips (Floating Glass spec §2): Files, Changes and Run (step 47, PO-approved 2026-11-20),
/// nothing else (one per `SidebarTab`).
/// Find in Files is a popup over the window (step 25), so it has no navigator item and no search button (user
/// decision 2026-11-05).
enum SidebarNavigatorItem: Sendable, Equatable, CaseIterable {
    case files
    case changes
    case run
    case sessions

    /// The sidebar view the chip shows.
    var tab: SidebarTab {
        switch self {
        case .files: .files
        case .changes: .changes
        case .run: .run
        case .sessions: .sessions
        }
    }

    /// The chip's glyph (`folder.fill` for the selected Files chip, `play.fill` for the selected Run chip; Changes has
    /// no
    /// fill variant).
    func symbolName(selected: Bool) -> String {
        switch self {
        case .files: selected ? SymbolName.navigatorFilesSelected : SymbolName.navigatorFiles
        case .changes: SymbolName.navigatorChanges
        case .run: selected ? SymbolName.navigatorRunSelected : SymbolName.navigatorRun
        case .sessions: selected ? SymbolName.navigatorSessionsSelected : SymbolName.navigatorSessions
        }
    }

    /// The chip's title ("Files", "Changes", "Run") in `locale`'s language: the table comes from that language's
    /// `.lproj`
    /// (`LocalizedBundle`), so the chip follows SwiftUI's `\.locale` like the `Text`s around it (renders, previews).
    func title(in locale: Locale) -> String {
        let bundle = LocalizedBundle.bundle(for: locale)
        return switch self {
        case .files: String(localized: "sidebar.tab.files", table: "Workspace", bundle: bundle, locale: locale)
        case .changes: String(localized: "sidebar.tab.changes", table: "Workspace", bundle: bundle, locale: locale)
        case .run: String(localized: "sidebar.tab.run", table: "Workspace", bundle: bundle, locale: locale)
        case .sessions:
            String(localized: "sidebar.tab.sessions", table: "Workspace", bundle: bundle, locale: locale)
        }
    }

    /// The chip selected for `tab`.
    static func item(for tab: SidebarTab) -> SidebarNavigatorItem? {
        allCases.first { $0.tab == tab }
    }
}
