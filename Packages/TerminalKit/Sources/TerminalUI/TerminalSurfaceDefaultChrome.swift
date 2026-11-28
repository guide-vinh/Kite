import SwiftUI

/// The package default chrome of `TerminalSurfaceView`, for hosts without their own: the terminal padded on the
/// window background, the error with Try Again in its place, and an exit bar with Restart once the shell ended.
public struct TerminalSurfaceDefaultChrome: View {
    let content: TerminalSurfaceContent
    let onRestart: () -> Void
    @Environment(\.locale) private var locale

    /// The error in place of the terminal, or the terminal with an exit bar once the shell ended.
    public var body: some View {
        if let message = content.errorMessage(locale: locale) {
            TerminalSurfaceErrorPlaceholder(message: message, onRetry: onRestart)
        } else {
            VStack(spacing: 0) {
                content.terminal
                    .padding(.vertical, TerminalUILayout.terminalVerticalPadding)
                    .padding(.horizontal, TerminalUILayout.terminalHorizontalPadding)
                if let exitMessage = content.exitMessage {
                    Divider()
                    TerminalSurfaceExitBar(message: exitMessage, onRestart: onRestart)
                }
            }
        }
    }
}
