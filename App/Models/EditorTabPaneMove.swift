import SwiftUI

/// The editor tab menu's pane item (SPLIT): "Split Right" while the editor area is one pane, "Move to Other Pane"
/// while it is split; disabled for a lone tab, which cannot split.
struct EditorTabPaneMove: Sendable, Equatable {
    let isSplit: Bool
    let isEnabled: Bool

    /// The item's title (table `Editor`).
    var title: LocalizedStringKey {
        isSplit ? "editor.tab.menu.moveToOtherPane" : "editor.tab.menu.splitRight"
    }
}
