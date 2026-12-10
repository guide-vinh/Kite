import CoreKit

/// The selected result line of Find in Files (the popup's ↑/↓, a click, Return).
extension FindInFilesViewModel {
    /// The match of the selected line, if it is listed.
    var selectedMatch: ContentSearchMatch? {
        FindResultSelection.match(for: selectedLine, in: groups)
    }

    /// Selects `id` (a click on a result line).
    func select(_ id: FindLineID) {
        selectedLine = id
    }

    /// ↑ (`-1`) / ↓ (`+1`): moves the selection over the result lines, skipping file headers, stopping at the ends.
    func moveSelection(by delta: Int) {
        selectedLine = FindResultSelection.moved(selectedLine, by: delta, in: groups)
    }

    /// Return: opens the selected line's file at its first match (`open(_:)`). `false` when nothing is selected.
    @discardableResult
    func openSelection() -> Bool {
        guard let match = selectedMatch else {
            return false
        }
        open(match)
        return true
    }

    /// The popup's Return: opens the selected line (`true`: the popup may close); without a selection (results not in
    /// yet) it searches at once instead (`false`).
    func confirmSelection() -> Bool {
        if openSelection() {
            return true
        }
        searchNow()
        return false
    }
}
