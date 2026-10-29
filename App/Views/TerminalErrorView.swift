import SwiftUI

/// Shown in a terminal tab that has no running shell because starting it failed.
struct TerminalErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("terminal.error.title", tableName: "Terminal")
            } icon: {
                Image(systemName: SymbolName.error)
            }
        } description: {
            Text(verbatim: message)
                .textSelection(.enabled)
        } actions: {
            Button(action: onRetry) {
                Text("terminal.retry", tableName: "Terminal")
            }
        }
        .padding(Layout.panePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
