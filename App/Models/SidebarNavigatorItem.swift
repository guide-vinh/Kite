/// The sidebar navigator's chips (Floating Glass spec §2): Files and Changes, nothing else. Find in Files is keyboard
/// only (⇧⌘F and the other search shortcuts): it still shows in the sidebar (`SidebarTab.search`), with neither chip
/// selected, but it has no navigator item and no search button (user decision 2026-11-05).
enum SidebarNavigatorItem: Sendable, Equatable, CaseIterable {
    case files
    case changes

    /// The sidebar view the chip shows.
    var tab: SidebarTab {
        switch self {
        case .files: .files
        case .changes: .changes
        }
    }

    /// The chip's glyph (`folder.fill` for the selected Files chip; Changes has no fill variant).
    func symbolName(selected: Bool) -> String {
        switch self {
        case .files: selected ? SymbolName.navigatorFilesSelected : SymbolName.navigatorFiles
        case .changes: SymbolName.navigatorChanges
        }
    }

    /// The chip selected for `tab`, or `nil` (Find in Files).
    static func item(for tab: SidebarTab) -> SidebarNavigatorItem? {
        allCases.first { $0.tab == tab }
    }
}
