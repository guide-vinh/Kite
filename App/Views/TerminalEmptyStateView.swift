import SwiftUI

/// Shown when every terminal tab was closed; the window stays open.
struct TerminalEmptyStateView: View {
    let canCreateTab: Bool
    let onNewTab: () -> Void

    var body: some View {
        EmptyStateView(
            style: .pane,
            systemImage: SymbolName.terminal,
            title: Text("terminal.empty.title", tableName: "Terminal"),
            message: Text("terminal.empty.message", tableName: "Terminal"),
            action: LabeledAction(title: Text("terminal.newTab", tableName: "Terminal"), isEnabled: canCreateTab) {
                onNewTab()
            }
        )
    }
}
