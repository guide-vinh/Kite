import SwiftUI
import TerminalUI

/// One tab's content: the hosted terminal inset 12 / 16 pt on the terminal surface (with the exit bar once its shell
/// ended), or the tab's error.
struct TerminalTabContentView: View {
    let tab: TerminalTab
    let isSelected: Bool
    /// Whether the tab may take the keyboard when it is shown on its own (`TerminalHostView`).
    let mayTakeFocus: @MainActor () -> Bool
    let onRestart: () -> Void
    let onFocusChange: (Bool) -> Void

    var body: some View {
        if let message = tab.errorMessage {
            TerminalErrorView(message: message, onRetry: onRestart)
        } else {
            VStack(spacing: 0) {
                TerminalHostView(
                    hostedView: tab.hostedView, isSelected: isSelected, mayTakeFocus: mayTakeFocus,
                    onFocusChange: onFocusChange
                )
                .padding(.vertical, Layout.terminalContentVerticalPadding)
                .padding(.horizontal, Layout.terminalContentHorizontalPadding)
                if let exitMessage = tab.exitMessage {
                    Divider()
                    TerminalExitBarView(message: exitMessage, onRestart: onRestart)
                }
            }
        }
    }
}
