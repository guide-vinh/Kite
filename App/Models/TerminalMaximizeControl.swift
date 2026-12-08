import SwiftUI

/// What the terminal header's maximize button needs (`TerminalMaximizeButton`): whether the terminal is maximized in
/// this window and the toggle (`WorkspaceViewModel.toggleTerminalMaximized`), with what the button shows for it (read
/// by tests too: a hosted window has no accessibility tree without an assistive client).
struct TerminalMaximizeControl {
    let isMaximized: Bool
    let toggle: @MainActor () -> Void
    /// While maximized: the bell button for another project of the window that rang (`TerminalBellJump`), shown
    /// after this button and Hide; `nil`: none.
    var bellJump: TerminalBellJump?
    /// Show Terminals as Tabs (ADR 2026-12-04 terminal-layout-mode), shown right before this button; `nil`: none (a
    /// panel on its own, or the editor strip's control).
    var showAsTabs: (@MainActor () -> Void)?
    /// Hide Terminal, shown right after this button, also while maximized; `nil`: none (as `showAsTabs`).
    var hide: (@MainActor () -> Void)?

    /// Arrows pointing out (maximize) or, while maximized, in (restore).
    var symbolName: String {
        isMaximized ? SymbolName.restoreLayout : SymbolName.maximizeTerminal
    }

    /// VoiceOver: selected while maximized (the label is the same in both states, `TerminalMaximizeHelpText.label`).
    var accessibilityTraits: AccessibilityTraits {
        isMaximized ? .isSelected : []
    }
}
