import SwiftUI

/// Shown when every terminal tab was closed; the window stays open.
struct TerminalEmptyStateView: View {
    let canCreateTab: Bool
    let onNewTab: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("terminal.empty.title", tableName: "Terminal")
            } icon: {
                Image(systemName: SymbolName.terminal)
            }
        } description: {
            Text("terminal.empty.message", tableName: "Terminal")
        } actions: {
            Button(action: onNewTab) {
                Text("terminal.newTab", tableName: "Terminal")
            }
            .disabled(!canCreateTab)
        }
        .padding(Layout.panePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
