import Foundation
import Observation

/// The sessions board's card in one project window (G3, DECISIONS 2026-11-25 "overlay card"): whether it is shown and
/// which row the keyboard has selected. The rows are the app-wide `SessionsBoardViewModel`'s; this holds only the
/// window's own state.
///
/// - `toggle(rows:)` (the Sessions Board key and menu item) opens it with the first row selected, or closes it.
/// - ↑/↓ move the selection (`MenuBarRowNavigation`); a selection whose row left the board falls back to the first row.
/// - Esc or a click outside closes it and gives the keyboard back (`dismiss()`, `restoreFocus`). Open and Review close
///   it first (`close()`): open then moves the keyboard to the tab's terminal; Review restores it before it reviews.
@MainActor
@Observable
final class SessionsBoardCardViewModel {
    private(set) var isPresented = false
    /// The keyboard's row (its id, the tab's); `nil` with no row.
    private(set) var selection: UUID?

    /// Gives the keyboard back to where it was when the card opened (installed by the card's `FocusRestoringAnchor`).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?

    /// Opens the card with the first of `rows` selected, or closes it (giving the keyboard back) when it is open.
    func toggle(rows: [MenuBarSessionRow]) {
        if isPresented {
            dismiss()
        } else {
            selection = rows.first?.id
            isPresented = true
        }
    }

    /// Esc or a click outside: closes and gives the keyboard back.
    func dismiss() {
        guard isPresented else {
            return
        }
        close()
        restoreFocus?()
    }

    /// Closes without moving the keyboard (an action that moves it itself follows).
    func close() {
        isPresented = false
    }

    /// ↑ or ↓ over `rows`. Returns whether the selection could move (there are rows).
    @discardableResult
    func move(_ move: MenuBarRowNavigation.Move, in rows: [MenuBarSessionRow]) -> Bool {
        let ids = rows.map(\.id)
        let current = selection.flatMap { ids.contains($0) ? $0 : nil }
        guard let target = MenuBarRowNavigation.target(from: current, move: move, in: ids) else {
            return false
        }
        selection = target
        return true
    }

    /// Selects `row` (a click).
    func select(_ row: MenuBarSessionRow) {
        selection = row.id
    }

    /// The selected row among `rows`; the first when the selection is gone (its tab closed) or unset.
    func selectedRow(in rows: [MenuBarSessionRow]) -> MenuBarSessionRow? {
        rows.first { $0.id == selection } ?? rows.first
    }
}
