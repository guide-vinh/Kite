import SwiftUI

/// Shown while the login-shell environment is still being resolved (no tab bar yet).
struct TerminalLoadingView: View {
    var body: some View {
        LoadingStateView(label: Text("terminal.loading", tableName: "Terminal"))
    }
}
