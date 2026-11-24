import SwiftUI

/// The default chrome's error: why the shell could not start, and Try Again. System colors and fonts only.
struct TerminalSurfaceErrorPlaceholder: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: TerminalUILayout.spacing) {
            Text("terminal.surface.error.title", tableName: "TerminalUI", bundle: .module)
                .font(.headline)
            Text(verbatim: message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
                .frame(maxWidth: TerminalUILayout.placeholderMessageMaxWidth)
            Button(action: onRetry) {
                Text("terminal.surface.retry", tableName: "TerminalUI", bundle: .module)
            }
        }
        .padding(TerminalUILayout.placeholderPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
