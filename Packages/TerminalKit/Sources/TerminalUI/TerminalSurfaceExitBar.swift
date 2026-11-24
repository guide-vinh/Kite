import SwiftUI

/// The default chrome's bar under a terminal whose shell ended: how it ended, and Restart. System colors only.
struct TerminalSurfaceExitBar: View {
    let message: String
    let onRestart: () -> Void

    var body: some View {
        HStack(spacing: TerminalUILayout.spacing) {
            Text(verbatim: message)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onRestart) {
                Text("terminal.surface.restart", tableName: "TerminalUI", bundle: .module)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .font(.callout)
        .padding(.horizontal, TerminalUILayout.barHorizontalPadding)
        .frame(minHeight: TerminalUILayout.barMinHeight)
        .background(.bar)
    }
}
