import SwiftUI

/// Shown under a terminal whose shell has ended (32 pt bar): how it ended, and a small bordered Restart button.
struct TerminalExitBarView: View {
    let message: String
    let onRestart: () -> Void

    var body: some View {
        HStack(spacing: Layout.spacingMedium) {
            Image(systemName: SymbolName.exited)
                .foregroundStyle(Palette.secondaryLabel)
                .accessibilityHidden(true)
            Text(verbatim: message)
                .foregroundStyle(Palette.secondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onRestart) {
                Label {
                    Text("terminal.restart", tableName: "Terminal")
                } icon: {
                    Image(systemName: SymbolName.restart)
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .font(Typography.callout)
        .padding(.horizontal, Layout.spacingLarge)
        .frame(minHeight: Layout.barMinHeight)
        .background(Palette.barMaterial)
    }
}
