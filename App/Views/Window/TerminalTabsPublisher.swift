import SwiftUI

/// Publishes `terminal` to the menu commands (`\.terminalTabs`) from a leaf of its own, or nothing when `nil`: in a
/// window's stack of projects only the shown project publishes (UX1-01).
struct TerminalTabsPublisher: ViewModifier {
    let terminal: TerminalTabsViewModel?

    func body(content: Content) -> some View {
        content.background {
            if let terminal {
                Color.clear.focusedSceneValue(\.terminalTabs, terminal)
            }
        }
    }
}
