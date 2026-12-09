import CoreKit
import Foundation

/// Running a Search Everywhere row, and the card's status line.
extension SearchEverywhereViewModel {
    /// Return: runs the selected row. While the files search of the typed text still runs, the rows on screen are an
    /// older text's: Return waits for the search, then runs the selected row of its results (AUDIT3 SE12).
    func confirm() {
        confirm(waitsLeft: Limits.searchEverywhereConfirmWaits)
    }

    private func confirm(waitsLeft: Int) {
        if waitsLeft > 0, isSearchingFiles, let search = files.searchTask {
            confirmTask = Task { [weak self] in
                await search.value
                guard let self, isPresented else {
                    return
                }
                confirm(waitsLeft: waitsLeft - 1) // A newer search (typed meanwhile) is waited for in turn.
            }
            return
        }
        guard let item = selectedItem else {
            return
        }
        confirm(item)
    }

    /// The files rows of the current tab are not yet the typed text's results.
    private var isSearchingFiles: Bool {
        (tab == .all || tab == .files) && files.resultQuery != files.query
    }

    /// A click on `item`, or Return on it: closes the card, then opens the file (at the typed line), runs the action
    /// (not a disabled one: the card stays open), opens Settings on the control or opens the Find in Files popup.
    func confirm(_ item: SearchEverywhereItem) {
        switch item {
        case let .file(row):
            let line = parsedQuery.line
            dismiss()
            if let line, !row.isDirectory {
                onOpenFileAtLine?(row.url, line)
            } else {
                files.confirm(row)
            }
        case let .action(entry, _):
            guard entry.isEnabled else {
                return
            }
            dismiss()
            // After the focus is back: the item acts on the key window's focused view, as from the menu.
            runTask = Task { @MainActor [context] in
                context.run(entry)
            }
        case let .setting(control, _, _, _):
            dismiss()
            context.settingsNavigation.show(control)
            openSettingsWindow?()
        case let .findInFiles(query):
            dismiss() // Gives the keyboard back first, so the popup gives it back there when it closes.
            onFindInFiles?(query)
        }
    }

    /// The line under the field when the sections have no rows: the index error or "Indexing…" for a files search,
    /// nothing while a files search runs, "No matches" for a query that found nothing, else the hint (an empty All
    /// tab). The All tab's Find in Files row (`textSearchItem`) shows under it.
    var statusText: String? {
        statusText(bundle: .main, locale: .current)
    }

    /// `statusText` in the overlay's language: `bundle` is its `\.locale`'s `.lproj` (`LocalizedBundle`).
    func statusText(bundle: Bundle, locale: Locale) -> String? {
        guard sectionItems.isEmpty else {
            return nil
        }
        let searchesFiles = (tab == .all || tab == .files) && !files.isQueryEmpty
        if searchesFiles, let failure = files.indexFailure {
            let reason = failure.message(locale: locale)
            return SearchText.quickOpenIndexFailed(reason: reason, bundle: bundle, locale: locale)
        }
        if searchesFiles, files.isIndexing {
            return String(localized: "quickOpen.indexing", table: "Search", bundle: bundle, locale: locale)
        }
        if searchesFiles, files.resultQuery != files.query {
            return nil // The search is still running: no "No matches" flash.
        }
        if !parsedQuery.text.trimmingCharacters(in: .whitespaces).isEmpty {
            return String(localized: "quickOpen.noMatches", table: "Search", bundle: bundle, locale: locale)
        }
        return String(localized: "searchEverywhere.hint", table: "Search", bundle: bundle, locale: locale)
    }
}
