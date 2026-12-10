/// One row of Search Everywhere: a file (Quick Open's row), a main-menu action or a Settings control, with the
/// matched characters of its title as UTF-16 ranges, or the All tab's hand-off to Find in Files ("Find in Files:
/// <query>", step 25 round C2). Pure.
enum SearchEverywhereItem: Identifiable, Equatable, Sendable {
    case file(QuickOpenRow)
    case action(MenuActionEntry, highlights: [Range<Int>])
    /// `title` is the control's label, `tabTitle` its Settings tab's name.
    case setting(SettingsControl, title: String, tabTitle: String, highlights: [Range<Int>])
    /// Opens the Find in Files popup searching `query` (the All tab's last row).
    case findInFiles(query: String)

    /// The tab that lists this kind of row (`.files`, `.actions` or `.settings`; `.all` for the Find in Files row,
    /// which only All lists).
    var kind: SearchEverywhereTab {
        switch self {
        case .file: .files
        case .action: .actions
        case .setting: .settings
        case .findInFiles: .all
        }
    }

    var id: String {
        switch self {
        case let .file(row): "file:" + row.id
        case let .action(entry, _): "action:" + entry.path.joined(separator: "\u{1F}")
        case let .setting(control, _, _, _): "setting:" + String(describing: control)
        case let .findInFiles(query): "findInFiles:" + query
        }
    }
}
