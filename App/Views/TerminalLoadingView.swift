import SwiftUI

/// Shown while the login-shell environment is still being resolved.
struct TerminalLoadingView: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text("terminal.loading", tableName: "Terminal")
            } icon: {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(Layout.panePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
