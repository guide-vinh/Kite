import SwiftUI

/// Shown under a terminal whose shell has ended (32 pt bar): how it ended, and a Restart button (`BarButtonStyle`).
struct TerminalExitBarView: View {
    let message: String
    let onRestart: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.spacingMedium)) {
            Image(systemName: SymbolName.exited)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityHidden(true)
            Text(verbatim: message)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onRestart) {
                Label {
                    Text("terminal.restart", tableName: "Terminal")
                } icon: {
                    Image(systemName: SymbolName.restart)
                }
            }
            .buttonStyle(BarButtonStyle()) // The title grows with the text size (G4 review).
        }
        .uiFont(Typography.callout)
        .padding(.horizontal, scale.length(Layout.spacingLarge))
        .frame(minHeight: scale.length(Layout.barMinHeight))
        .background(Palette.barMaterial)
    }
}
