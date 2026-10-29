import SwiftUI

/// Non-blocking notice: the login-shell environment could not be captured, so the app's environment is used.
struct TerminalFallbackNoticeView: View {
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.terminalBarSpacing) {
            Image(systemName: SymbolName.notice)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("terminal.fallback.notice", tableName: "Terminal")
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDismiss) {
                Image(systemName: SymbolName.dismiss)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("terminal.fallback.dismiss", tableName: "Terminal"))
            .help(Text("terminal.fallback.dismiss", tableName: "Terminal"))
        }
        .padding(Layout.terminalBarPadding)
        .background(.bar)
    }
}
