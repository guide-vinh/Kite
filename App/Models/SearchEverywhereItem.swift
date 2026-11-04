/// One row of Search Everywhere: a file (Quick Open's row), a main-menu action or a Settings control, with the
/// matched characters of its title as UTF-16 ranges. Pure.
enum SearchEverywhereItem: Identifiable, Equatable, Sendable {
    case file(QuickOpenRow)
    case action(MenuActionEntry, highlights: [Range<Int>])
    /// `title` is the control's label, `tabTitle` its Settings tab's name.
    case setting(SettingsControl, title: String, tabTitle: String, highlights: [Range<Int>])

    /// The tab that lists this kind of row (`.files`, `.actions` or `.settings`).
    var kind: SearchEverywhereTab {
        switch self {
        case .file: .files
        case .action: .actions
        case .setting: .settings
        }
    }

    var id: String {
        switch self {
        case let .file(row): "file:" + row.id
        case let .action(entry, _): "action:" + entry.path.joined(separator: "\u{1F}")
        case let .setting(control, _, _, _): "setting:" + String(describing: control)
        }
    }
}
