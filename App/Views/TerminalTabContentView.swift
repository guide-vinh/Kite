import SwiftUI

/// One tab's content: the hosted terminal (with the exit bar once its shell ended), or the tab's error.
struct TerminalTabContentView: View {
    let tab: TerminalTab
    let isSelected: Bool
    let onRestart: () -> Void
    let onFocusChange: (Bool) -> Void

    var body: some View {
        if let message = tab.errorMessage {
            TerminalErrorView(message: message, onRetry: onRestart)
        } else {
            VStack(spacing: 0) {
                TerminalHostView(hostedView: tab.hostedView, isSelected: isSelected, onFocusChange: onFocusChange)
                if let exitMessage = tab.exitMessage {
                    Divider()
                    TerminalExitBarView(message: exitMessage, onRestart: onRestart)
                }
            }
        }
    }
}
