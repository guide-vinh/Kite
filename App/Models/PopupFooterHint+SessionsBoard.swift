import SwiftUI

/// The sessions board card's footer (G3): every key the card takes, visible (no hover hint): ↑↓ Navigate, ↩ Open,
/// ⌘↩ Review (only when the selected row can be reviewed) and esc Close (the card has no field row to carry esc).
extension PopupFooterHint {
    /// ⌘↩ reviews the selected session's changes.
    static var reviewSession: PopupFooterHint {
        PopupFooterHint(
            keys: [ShortcutRegistry.sessionsBoardReview],
            title: Text("sessionsBoard.footer.review", tableName: "Workspace")
        )
    }

    /// Esc closes the card and gives the keyboard back.
    static var closeCard: PopupFooterHint {
        PopupFooterHint(
            keys: [Shortcut(key: KeyEquivalent.escape.character, modifiers: [])],
            title: Text("sessionsBoard.footer.close", tableName: "Workspace")
        )
    }

    /// The hints while a row is selected, Review only when that row can be reviewed; with no row, Close alone.
    static func sessionsBoardFooter(hasRow: Bool, canReview: Bool) -> [PopupFooterHint] {
        guard hasRow else {
            return [.closeCard]
        }
        return [.navigate, .open] + (canReview ? [.reviewSession] : []) + [.closeCard]
    }
}
