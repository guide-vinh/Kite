import SwiftUI

/// Shown in a terminal tab that has no running shell because starting it failed.
struct TerminalErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        EmptyStateView(
            style: .pane,
            systemImage: SymbolName.terminalUnavailable,
            title: Text("terminal.error.title", tableName: "Terminal"),
            message: Text(verbatim: message),
            isMessageSelectable: true,
            action: LabeledAction(title: Text("terminal.retry", tableName: "Terminal")) {
                onRetry()
            }
        )
    }
}
