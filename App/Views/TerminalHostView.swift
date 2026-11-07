import AppKit
import SwiftUI

/// Hosts a terminal session's `NSView` (owned by the session, never recreated here).
///
/// Copy, Paste and Select All reach the terminal view through the standard Edit menu and the responder chain
/// (`copy:`, `paste:`, `selectAll:` are implemented by the session view); no custom shortcuts are added.
struct TerminalHostView: NSViewRepresentable {
    let hostedView: NSView?
    let isSelected: Bool
    /// Asked before the tab takes the keyboard on its own (shown, or its session view replaced): not while a card is
    /// open.
    let mayTakeFocus: @MainActor () -> Bool
    let onFocusChange: (Bool) -> Void

    func makeNSView(context _: Context) -> TerminalHostContainerView {
        TerminalHostContainerView()
    }

    func updateNSView(_ container: TerminalHostContainerView, context _: Context) {
        container.onFocusChange = onFocusChange
        container.mayTakeFocus = mayTakeFocus
        container.update(hostedView: hostedView, isSelected: isSelected)
    }
}
