import SwiftUI
import TerminalUI

/// One tab's content: its surface's terminal inset 12 / 16 pt on the terminal surface (with the exit bar once its
/// shell ended, or a restored tab's Resume offer while it has one, G4), or the tab's error. Kite's own status views
/// are the surface view's chrome (ADR 2026-11-24, TEMB).
struct TerminalTabContentView: View {
    let tab: TerminalTab
    let isSelected: Bool
    /// Whether the tab may take the keyboard when it is shown on its own (`TerminalHostView`).
    let mayTakeFocus: @MainActor () -> Bool
    /// Whether the tab is still in this pane (the editor area or the panel), read at each update of its terminal's
    /// container: a late update of a pane the tab has left must not show it there (BLANKTERM).
    let isPlacedHere: @MainActor () -> Bool
    let onRestart: () -> Void
    let onFocusChange: (Bool) -> Void
    /// The Resume offer to show (`TerminalTabsViewModel.resumeOffer(ofTab:)`); `nil`: none.
    var resumeOffer: TerminalAgentResume?
    var onResume: () -> Void = {}
    var onDismissResume: () -> Void = {}
    @Environment(\.locale) private var locale

    var body: some View {
        TerminalSurfaceView(
            surface: tab.surface, isSelected: isSelected, mayTakeFocus: mayTakeFocus, isPlacedHere: isPlacedHere,
            onFocusChange: onFocusChange
        ) { content in
            if let message = content.errorMessage(locale: locale) {
                TerminalErrorView(message: message, onRetry: onRestart)
            } else {
                VStack(spacing: 0) {
                    content.terminal
                        .padding(.vertical, Layout.terminalContentVerticalPadding)
                        .padding(.horizontal, Layout.terminalContentHorizontalPadding)
                    if let exitMessage = content.exitMessage {
                        Divider()
                        TerminalExitBarView(message: exitMessage, onRestart: onRestart)
                    } else if let resumeOffer {
                        Divider()
                        TerminalResumeBarView(offer: resumeOffer, onResume: onResume, onDismiss: onDismissResume)
                    }
                }
            }
        }
    }
}
