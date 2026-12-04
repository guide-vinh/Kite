import Foundation

/// Maximize for a terminal in the editor area (TERMTAB, live0110 item 6): the editor area takes the whole content area
/// of the project window (the sidebar column and the terminal panel hidden), as Maximize Terminal does for the panel
/// (`+Maximize`). Same snapshot, same restore (`restoreLayout`), so the toggle puts back the exact layout it replaced.
/// Not remembered across relaunch (only Maximize Terminal is, `AppSettings.terminalMaximizedProjects`).
extension ToolWindowsViewModel {
    /// The editor strip's maximize button and, while the acting terminal is in the editor area, Maximize Terminal's
    /// key: maximizes the editor area, or restores the layout while any pane is maximized.
    func toggleEditorMaximized() {
        if isMaximized {
            restoreLayout()
        } else {
            maximizeEditor()
        }
    }

    /// Shows the editor area alone and gives the keyboard to its active tab; nothing while a pane is maximized.
    func maximizeEditor() {
        guard !isMaximized else {
            return
        }
        enterMaximized(replacing: TerminalMaximizeSnapshot(
            isSidebarVisible: isSidebarVisible,
            sidebarTab: sidebarTab,
            isTerminalVisible: isTerminalVisible,
            focusOwner: focusedToolWindow,
            pane: .editor
        ))
        _ = focusEditor() // `false` only without an editor tab; the button shows only with a terminal tab.
    }

    /// Brings the editor area on screen before an editor-area terminal is shown: a maximized terminal panel restores
    /// the layout; a maximized editor area stays (it is on screen).
    func revealEditorArea() {
        if isTerminalMaximized {
            restoreLayout(restoringFocus: false)
        }
    }
}
