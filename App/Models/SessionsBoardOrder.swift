import Foundation

/// The sessions board's row order (G3, PO decision D1 2026-12-06), pure. The board shows no project headers, so it
/// does not keep the menu bar's per-project groups: every row that waits for the user comes first, then the rest.
///
/// - **Waiting:** `MenuBarSessionState.needsUser` (Needs you or Error), the test the menu bar and "Next session that
///   needs you" use.
/// - **Secondary order:** a stable partition of the snapshot's rows, so each part keeps the menu bar's order (groups
///   with a waiting row first, then rail order and tab order). The menu bar itself is unchanged.
enum SessionsBoardOrder {
    /// - Parameter rows: the snapshot's rows, in its order.
    static func rows(_ rows: [MenuBarSessionRow]) -> [MenuBarSessionRow] {
        rows.filter(\.state.needsUser) + rows.filter { !$0.state.needsUser }
    }
}
