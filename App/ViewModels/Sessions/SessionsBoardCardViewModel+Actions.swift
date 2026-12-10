import Foundation

/// The card's row actions over the app-wide board (G3): each closes the card first, so nothing of it stays on screen
/// while Kite jumps to another window.
extension SessionsBoardCardViewModel {
    /// A click on a row, or ↩: the card closes without moving the keyboard, then the board jumps to the row's tab and
    /// focuses its terminal.
    func open(_ row: MenuBarSessionRow, board: SessionsBoardViewModel) {
        select(row)
        close()
        board.open(row)
    }

    /// Review (its button, or ⌘↩): the card closes and gives the keyboard back, then G2's session changes open for the
    /// row's tab. Does nothing for a row that cannot be reviewed (its reason shows instead). Returns whether it acted.
    @discardableResult
    func review(_ row: MenuBarSessionRow, board: SessionsBoardViewModel) -> Bool {
        select(row)
        guard board.canReview(row) else {
            return false
        }
        dismiss()
        board.review(row)
        return true
    }

    /// A row's Send to Coordinator… (G9): the same item, closing the card (without moving the keyboard: the sheet
    /// takes it) before `entry` acts.
    func sendToCoordinator(_ entry: HubHandoffMenuEntry) -> HubHandoffMenuEntry {
        HubHandoffMenuEntry(reason: entry.reason, menuLine: entry.menuLine) { [weak self] in
            self?.close()
            entry.action()
        }
    }

    /// ↩ on the selected row. Returns whether there was one.
    @discardableResult
    func openSelected(board: SessionsBoardViewModel) -> Bool {
        guard let row = selectedRow(in: board.rows) else {
            return false
        }
        open(row, board: board)
        return true
    }

    /// ⌘↩ on the selected row. Returns whether it reviewed.
    @discardableResult
    func reviewSelected(board: SessionsBoardViewModel) -> Bool {
        guard let row = selectedRow(in: board.rows) else {
            return false
        }
        return review(row, board: board)
    }
}
