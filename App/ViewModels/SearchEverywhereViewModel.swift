import Foundation
import Observation

/// Search Everywhere (double-⇧, Go to File, Find Action): one card with the tabs All / Files / Actions / Settings and
/// one field. One per project window (`WorkspaceViewModel.searchEverywhere`).
///
/// - Files is Quick Open (`files`, the window's `QuickOpenViewModel`): the same index, async search and rows; an empty
///   query lists the open tabs, most recently used first. Shown while the card is, `files.isPresented` is `true`, so
///   index changes search again.
/// - Actions are the main menu's items, read when the card opens (`SearchEverywhereContext.actions`); a disabled one is
///   dimmed and does not run. Running one closes the card and performs the item on the window that was key.
/// - Settings are the settings catalog (`SettingsControl`); choosing one opens Settings on that control.
/// - `>` as the first character switches to Actions; `name:N` (`name:N:C`) goes to that line of the chosen file.
/// - All ends with a "Find in Files: <query>" row for a non-blank query (`textSearchItem`); running it opens the Find
///   in Files popup searching the field's text, without a `:N` suffix (`onFindInFiles`).
/// - Return while the files search of the typed text still runs waits for it, so it never runs a row of an older text
///   (`confirm()`).
/// - Ranking is fuzzy (`SearchEverywhereRanking`). An empty query lists recent items first: recent files and, in All,
///   only the actions run this app session.
/// - Keys (`QuickOpenField`): ↑/↓ move, Return runs, Tab / ⇧Tab switch tabs [design choice: IntelliJ's keys], Esc
///   closes and gives the keyboard back to the view that had it (`restoreFocus`).
@MainActor
@Observable
final class SearchEverywhereViewModel: QuickOpenFieldModel {
    private(set) var isPresented = false
    private(set) var tab: SearchEverywhereTab = .all
    /// The field's text; every change filters again (and searches the index for Files / All).
    var query = "" {
        didSet {
            if query != oldValue {
                queryChanged()
            }
        }
    }

    private(set) var selectedIndex = 0
    /// The main menu's actions, read when the card opened.
    private(set) var actionEntries: [MenuActionEntry] = []

    @ObservationIgnored let files: QuickOpenViewModel
    @ObservationIgnored let context: SearchEverywhereContext
    @ObservationIgnored private let bundle: Bundle
    @ObservationIgnored private let locale: Locale
    /// The latest action run (awaited by tests).
    @ObservationIgnored var runTask: Task<Void, Never>?
    /// A Return that waits for the files search of the typed text before it runs the top row (AUDIT3 SE12; awaited by
    /// tests).
    @ObservationIgnored var confirmTask: Task<Void, Never>?
    /// Opens a file and moves its caret to a line (set by the workspace).
    @ObservationIgnored var onOpenFileAtLine: (@MainActor (URL, LineColumnQuery) -> Void)?
    /// Opens the Find in Files popup searching a text (set by the workspace).
    @ObservationIgnored var onFindInFiles: (@MainActor (String) -> Void)?
    /// Gives the keyboard back to the view that had it before the card took it (set by the card's field).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?
    /// Brings the Settings window forward (set by the card's view, which has SwiftUI's `openSettings`).
    @ObservationIgnored var openSettingsWindow: (@MainActor () -> Void)?

    init(
        files: QuickOpenViewModel,
        context: SearchEverywhereContext,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) {
        self.files = files
        self.context = context
        self.bundle = bundle
        self.locale = locale
    }

    /// The parsed field text (`>` and `:N:C` handled).
    var parsedQuery: SearchEverywhereQuery {
        SearchEverywhereQuery(query)
    }

    /// The rows of the current tab, grouped by kind (several groups only in All).
    var sections: [SearchEverywhereSection] {
        let text = parsedQuery.text
        let isEmpty = text.trimmingCharacters(in: .whitespaces).isEmpty
        return SearchEverywhereRanking.sections(
            tab: tab,
            files: includes(.files) ? files.rows.map(SearchEverywhereItem.file) : [],
            actions: includes(.actions)
                ? SearchEverywhereRanking.actions(
                    actionEntries, query: text, recent: context.recentActions, onlyRecent: tab == .all
                )
                : [],
            settings: includes(.settings) && !(tab == .all && isEmpty)
                ? SearchEverywhereRanking.settings(settingsCandidates, query: text)
                : []
        )
    }

    /// The rows of the sections (files, actions, settings) in list order.
    var sectionItems: [SearchEverywhereItem] {
        sections.flatMap(\.items)
    }

    /// The All tab's "Find in Files: <query>" row, after the sections: for a query that is not blank. A `name:N`
    /// query searches for `name`, as the files above it do (AUDIT3 SE11).
    var textSearchItem: SearchEverywhereItem? {
        let parsed = parsedQuery
        let text = parsed.line == nil ? query : parsed.text
        guard tab == .all, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return .findInFiles(query: text)
    }

    /// Every row in list order (the selection moves over these): the sections' rows, then the Find in Files row.
    var items: [SearchEverywhereItem] {
        sectionItems + (textSearchItem.map { [$0] } ?? [])
    }

    var selectedItem: SearchEverywhereItem? {
        let items = items
        return items.indices.contains(selectedIndex) ? items[selectedIndex] : nil
    }

    /// Shows the card on `tab` with an empty field and the main menu's actions as they are now. While the card is
    /// already open (double-⇧ again, Go to File, Find Action) it only moves to `tab` and keeps the typed query
    /// (AUDIT3 SE9, decision 2026-12-04-search-everywhere-reopen-keeps-query).
    func present(_ tab: SearchEverywhereTab) {
        guard !isPresented else {
            select(tab)
            return
        }
        actionEntries = context.actions.actions()
        self.tab = tab
        files.present(.files)
        query = ""
        selectedIndex = 0
        isPresented = true
    }

    /// Esc or a click outside: closes the card and gives the keyboard back.
    func dismiss() {
        guard isPresented else {
            return
        }
        isPresented = false
        files.dismiss()
        restoreFocus?()
    }

    /// A click on a tab.
    func select(_ tab: SearchEverywhereTab) {
        guard tab != self.tab else {
            return
        }
        self.tab = tab
        selectedIndex = 0
        files.query = includes(.files) ? parsedQuery.text : ""
    }

    /// Tab (`+1`) / ⇧Tab (`-1`): the next / previous tab, wrapping around.
    func switchTab(by delta: Int) -> Bool {
        select(tab.moved(by: delta))
        return true
    }

    /// ↑ (`-1`) / ↓ (`+1`): clamped to the rows.
    func moveSelection(by delta: Int) {
        let count = items.count
        guard count > 0 else {
            return
        }
        selectedIndex = min(max(selectedIndex + delta, 0), count - 1)
    }

    /// The files tab's text changed, or the tab did: the files search follows; the selection goes back to the top.
    private func queryChanged() {
        let parsed = parsedQuery
        if parsed.switchesToActions {
            tab = .actions
            query = parsed.text // Consumes the `>`; runs this again.
            return
        }
        selectedIndex = 0
        files.query = includes(.files) ? parsed.text : ""
    }

    /// Whether the current tab lists `kind`.
    private func includes(_ kind: SearchEverywhereTab) -> Bool {
        tab == .all || tab == kind
    }

    private var settingsCandidates: [SearchEverywhereRanking.SettingsCandidate] {
        SettingsControl.allCases.map { control in
            SearchEverywhereRanking.SettingsCandidate(
                control: control,
                title: control.title(bundle: bundle, locale: locale),
                tabTitle: control.tab.title(bundle: bundle, locale: locale),
                keywords: control.keywords(bundle: bundle, locale: locale)
            )
        }
    }
}
