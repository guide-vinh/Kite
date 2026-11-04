import Foundation

/// Running a Search Everywhere row, and the card's status line.
extension SearchEverywhereViewModel {
    /// Return: runs the selected row.
    func confirm() {
        guard let item = selectedItem else {
            return
        }
        confirm(item)
    }

    /// A click on `item`, or Return on it: closes the card, then opens the file (at the typed line), runs the action
    /// (not a disabled one: the card stays open) or opens Settings on the control.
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
        }
    }

    /// The line under the field when there are no rows: the index error or "Indexing…" for a files search, nothing
    /// while a files search runs, "No matches" for a query that found nothing, else the hint (an empty All tab).
    var statusText: String? {
        guard items.isEmpty else {
            return nil
        }
        let searchesFiles = (tab == .all || tab == .files) && !files.isQueryEmpty
        if searchesFiles, let failure = files.indexFailure {
            return SearchText.quickOpenIndexFailed(reason: failure.localizedDescription)
        }
        if searchesFiles, files.isIndexing {
            return String(localized: "quickOpen.indexing", table: "Search")
        }
        if searchesFiles, files.resultQuery != files.query {
            return nil // The search is still running: no "No matches" flash.
        }
        if !parsedQuery.text.trimmingCharacters(in: .whitespaces).isEmpty {
            return String(localized: "quickOpen.noMatches", table: "Search")
        }
        return String(localized: "searchEverywhere.hint", table: "Search")
    }
}
