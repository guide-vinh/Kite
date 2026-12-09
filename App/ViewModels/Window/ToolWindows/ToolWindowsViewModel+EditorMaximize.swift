import Foundation

/// Maximize for a terminal in the editor area (TERMTAB, live0110 item 6): the editor area takes the whole content area
/// of the project window (the sidebar column and the terminal panel hidden), as Maximize Terminal does for the panel
/// (`+Maximize`). Same snapshot, same restore (`restoreLayout`), so the toggle puts back the exact layout it replaced.
/// Remembered across relaunch per project (`AppSettings.editorMaximizedProjects`, MAXRESTORE): the window maximizes
/// the editor area again once its restored terminals are in the strip, and only when one is.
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
        remember(.editor)
        _ = focusEditor() // `false` only without an editor tab; the button shows only with a terminal tab.
    }

    /// Once the project's first terminals settled (restored or not): a project that closed with the editor area
    /// maximized maximizes it again when the strip holds a terminal (`hasTerminalTab`), its restore layout being the
    /// stored one; else (no terminal came back, or a pane is maximized already) it is forgotten. Only the first call
    /// after the window opened acts.
    func applyRememberedEditorMaximize(hasTerminalTab: Bool) {
        guard pendingEditorMaximize else {
            return
        }
        pendingEditorMaximize = false
        guard hasTerminalTab, !isMaximized else {
            if !isMaximized {
                remember(nil)
            }
            return
        }
        enterMaximized(replacing: TerminalMaximizeSnapshot(
            isSidebarVisible: isSidebarVisible,
            sidebarTab: sidebarTab,
            isTerminalVisible: isTerminalVisible,
            focusOwner: nil,
            pane: .editor
        ))
        _ = focusEditor() // The editor area is all that is shown; a terminal tab is in it.
    }

    /// Brings the editor area on screen before an editor-area terminal is shown: a maximized terminal panel restores
    /// the layout; a maximized editor area stays (it is on screen). `ContainerReveal`: the terminal layout does not
    /// change whether the editor area is shown.
    func revealEditorArea() {
        reveal(.editorArea, showsTerminalsAsTabs: false)
    }
}
