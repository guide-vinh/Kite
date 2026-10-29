import SwiftUI

/// Shown under a terminal whose shell has ended: how it ended, and a Restart button.
struct TerminalExitBarView: View {
    let message: String
    let onRestart: () -> Void

    var body: some View {
        HStack(spacing: Layout.terminalBarSpacing) {
            Text(verbatim: message)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onRestart) {
                Label {
                    Text("terminal.restart", tableName: "Terminal")
                } icon: {
                    Image(systemName: SymbolName.restart)
                }
            }
        }
        .padding(Layout.terminalBarPadding)
        .background(.bar)
    }
}
