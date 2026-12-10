import Foundation

/// What the project quick switcher's keys do to a row (project switcher spec §4). Every open goes through the rail's
/// existing paths: an open project through `switchTo`, a recent one through `openRecent`, which also reports a failure
/// to the window's banner and leaves the recents alone.
extension ProjectSwitcherViewModel {
    /// Return: confirms the selected row.
    func confirm() {
        guard let row = selectedRow else {
            return
        }
        confirm(row)
    }

    /// Return or a click on `row`. The card goes first, so it is gone when the user comes back to this window. A
    /// missing folder is never opened: the card stays, with the row selected.
    func confirm(_ row: ProjectSwitcherRow) {
        guard isPresented, let context else {
            return
        }
        switch row.kind {
        case .current:
            dismiss()
        case .open:
            dismiss()
            rail.switchTo(row.url, from: context.projectURL)
        case .recent:
            dismiss()
            let (rail, item) = (rail, row.recentItem)
            openTask = Task {
                await rail.openRecent(item, reportingTo: context.errors, presenter: context.presenter)
            }
        case .missing:
            select(row, at: rows.firstIndex { $0.id == row.id } ?? 0)
        }
    }

    /// ⌘⌫ with an empty field removes the selected recent; with text, or on an open project, it keeps its text meaning.
    func deleteToBeginningOfLine() -> Bool {
        guard query.isEmpty, let row = selectedRow, row.isRemovable else {
            return false
        }
        remove(row)
        return true
    }

    /// Drops `row` from the recents (⌘⌫ or its context menu). When it was selected, the selection moves to the next
    /// row,
    /// or the last one. The check starts over: the list changed, so a running one stops applying its results.
    func remove(_ row: ProjectSwitcherRow) {
        guard row.isRemovable else {
            return
        }
        let position = selectedRow?.id == row.id ? selectedIndex : nil
        source.removeRecent(row.url)
        if let position {
            let rows = rows
            let target = min(position, rows.count - 1)
            select(rows.indices.contains(target) ? rows[target] : nil, at: max(target, 0))
        }
        startFolderCheck()
    }
}
