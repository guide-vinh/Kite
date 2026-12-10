import CoreKit
import Foundation
import Observation

/// Quick Open (Go to File) and Recent Files: the query, results and selection. Go to File is shown as Search
/// Everywhere's Files tab (`SearchEverywhereViewModel` drives this model's query and shows its rows; `isPresented` is
/// `true` while that card is shown); Recent Files has its own card (`QuickOpenOverlay`).
///
/// Recent Files (`QuickOpenMode.recentFiles`) lists the window's open tabs in recent order (`recentFiles`, the previous
/// tab first) and filters them by typing with Quick Open's fuzzy matcher (`RecentFilesFilter`); it never searches the
/// index. Return opens the row's tab and focuses its editor (`onOpenRecentFile`).
///
/// Each query change cancels the previous search and searches the index again (no debounce: a keystroke costs a few
/// milliseconds, `make perf-search-debug`); the selection goes back to the first row. An empty query lists the open
/// editor tabs as the workspace orders them (`openTabFiles`: most recently used first, the previous tab first).
/// ↑/↓ clamp at the first and last row ([design choice] Xcode's Open Quickly does not wrap either). Return or a click
/// confirms: a file opens like a tree click (`onOpenFile`, the workspace's `select(_:)`), a folder is revealed and
/// selected in the
/// tree on the Files tab (`onRevealFolder`). Esc or a click outside dismisses. When the index could not be built the
/// card shows the error instead of "Indexing…" (`indexFailure`), and showing the card again rebuilds it ([design
/// choice] retry on the next ⌘P rather than a Retry button: no extra control in the card, and the user's next
/// attempt is the natural moment to try again).
@MainActor
@Observable
final class QuickOpenViewModel: QuickOpenFieldModel {
    private(set) var isPresented = false
    private(set) var mode: QuickOpenMode = .files
    /// The field's text; every change searches again.
    var query = "" {
        didSet {
            if query != oldValue {
                search()
            }
        }
    }

    private(set) var rows: [QuickOpenRow] = []
    private(set) var selectedIndex = 0
    /// The query whose results `rows` hold (`nil` while the newest search runs).
    private(set) var resultQuery: String?

    @ObservationIgnored let index: ProjectIndexController
    @ObservationIgnored private let projectRoot: URL
    @ObservationIgnored private(set) var searchTask: Task<Void, Never>?
    /// The open editor tabs' files for an empty query, most recently used first (set by the workspace).
    @ObservationIgnored var openTabFiles: (@MainActor () -> [URL])?
    /// Opens a file result like a click in the tree (set by the workspace).
    @ObservationIgnored var onOpenFile: (@MainActor (URL) -> Void)?
    /// The open tabs' files for Recent Files, in recent order (set by the workspace).
    @ObservationIgnored var recentFiles: (@MainActor () -> [URL])?
    /// Opens a Recent Files row: activates its tab and focuses the editor (set by the workspace).
    @ObservationIgnored var onOpenRecentFile: (@MainActor (URL) -> Void)?
    /// Reveals and selects a folder result in the tree (set by the workspace).
    @ObservationIgnored var onRevealFolder: (@MainActor (URL) -> Void)?
    /// Gives the keyboard back to the view that had it before Recent Files' card took it (set by that card's field;
    /// Search Everywhere's card has its own).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?

    init(projectRoot: URL, index: ProjectIndexController) {
        self.projectRoot = projectRoot
        self.index = index
    }

    /// "Indexing…": the index has not finished its first build, and the latest build did not fail.
    var isIndexing: Bool {
        mode == .files && !index.isReady && index.failure == nil
    }

    /// The latest index build failed: the card shows this error (a readable message) instead of results.
    var indexFailure: SearchError? {
        mode == .files ? index.failure : nil
    }

    /// "No matches": the index is ready, the query is not empty and its search found nothing.
    var showsNoMatches: Bool {
        let isSearched = mode == .recentFiles || (index.isReady && indexFailure == nil)
        return isSearched && !isQueryEmpty && resultQuery == query && rows.isEmpty
    }

    /// Recent Files with an empty query and no open tab: the card says there are no open files.
    var showsNoRecentFiles: Bool {
        mode == .recentFiles && isQueryEmpty && rows.isEmpty
    }

    /// Whether the rows are the open editor tabs (empty query).
    var isQueryEmpty: Bool {
        query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var selectedRow: QuickOpenRow? {
        rows.indices.contains(selectedIndex) ? rows[selectedIndex] : nil
    }

    /// Shows the card in `mode` with an empty query (the open tabs). Go to File rebuilds the index if its latest build
    /// failed.
    func present(_ mode: QuickOpenMode = .files) {
        self.mode = mode
        query = ""
        isPresented = true
        if mode == .files {
            index.retryIfFailed()
        }
        search()
    }

    /// Esc, a click outside, a confirmed row or another card: closes the card and gives the keyboard back.
    func dismiss() {
        isPresented = false
        searchTask?.cancel()
        searchTask = nil
        restoreFocus?()
    }

    /// ↑ (`-1`) / ↓ (`+1`): clamped to the rows.
    func moveSelection(by delta: Int) {
        guard !rows.isEmpty else { return }
        selectedIndex = min(max(selectedIndex + delta, 0), rows.count - 1)
    }

    /// Return: confirms the selected row.
    func confirm() {
        guard let row = selectedRow else { return }
        confirm(row)
    }

    /// A click on `row`: dismisses the card, then opens the file or reveals the folder.
    func confirm(_ row: QuickOpenRow) {
        dismiss()
        if mode == .recentFiles {
            onOpenRecentFile?(row.url)
        } else if row.isDirectory {
            onRevealFolder?(row.url)
        } else {
            onOpenFile?(row.url)
        }
    }

    /// The index changed (first build, rebuild, update): a shown query is searched again.
    func indexChanged() {
        guard isPresented, mode == .files, !isQueryEmpty else { return }
        search()
    }

    /// Searches for the current query (cancelling the previous search). Returns the task (awaited by tests).
    @discardableResult
    func search() -> Task<Void, Never> {
        searchTask?.cancel()
        let current = query
        if mode == .recentFiles {
            let files = recentFiles?() ?? []
            show(
                RecentFilesFilter.rows(files: files, query: current, root: projectRoot, limit: Limits.quickOpenMaxRows),
                for: current
            )
            searchTask = nil
            return Task {}
        }
        guard !isQueryEmpty else {
            show(openTabRows(), for: current)
            searchTask = nil
            return Task {}
        }
        resultQuery = nil
        let task = Task { [weak self, index, projectRoot] in
            let matches = await index.search(current, limit: Limits.quickOpenMaxRows)
            guard !Task.isCancelled, let self, query == current else { return }
            show(matches.map { QuickOpenRow(match: $0, root: projectRoot) }, for: current)
        }
        searchTask = task
        return task
    }

    private func show(_ newRows: [QuickOpenRow], for query: String) {
        rows = newRows
        resultQuery = query
        selectedIndex = 0
    }

    private func openTabRows() -> [QuickOpenRow] {
        let files = openTabFiles?() ?? []
        return files.prefix(Limits.quickOpenMaxRows).map { QuickOpenRow(file: $0, root: projectRoot) }
    }
}
