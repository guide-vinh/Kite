import Foundation

/// Maximize Terminal (brief 42 A): the terminal panel takes the whole content area of the project window, and the same
/// toggle puts back the layout it replaced (`TerminalMaximizeSnapshot`: sidebar shown, its segment, terminal shown, the
/// focus owner). The shown / hidden keys and the pane sizes are never written by it, so restoring is exact and other
/// windows are unaffected. The project is remembered in `AppSettings.terminalMaximizedProjects` across relaunch.
///
/// Focus: maximizing asks the terminal for keyboard focus (its active tab); restoring gives it back to the tool window
/// or the editor that had it, or to `focusFallback()` when that is gone. A tool window key while maximized restores
/// the layout and then shows and focuses that tool window (the Terminal key keeps the terminal shown).
extension ToolWindowsViewModel {
    /// The toggle (View > Tool Windows > Maximize Terminal, its key, the header button, a double click on the divider).
    func toggleTerminalMaximized() {
        if isMaximized {
            restoreLayout()
        } else {
            maximizeTerminal()
        }
    }

    /// Shows the terminal alone and focuses it; nothing when it is maximized already.
    func maximizeTerminal() {
        guard !isMaximized else {
            return
        }
        enterMaximized(replacing: TerminalMaximizeSnapshot(
            isSidebarVisible: isSidebarVisible,
            sidebarTab: sidebarTab,
            isTerminalVisible: isTerminalVisible,
            focusOwner: focusedToolWindow
        ))
        remember(.terminal)
        requestFocus(.terminal)
    }

    /// Puts the layout maximizing replaced back; with `restoringFocus`, focus goes back to its owner as well (an
    /// action that restores before acting moves focus itself). Nothing when no pane is maximized.
    func restoreLayout(restoringFocus: Bool = true) {
        guard let snapshot = leaveMaximized() else {
            return
        }
        remember(nil)
        if restoringFocus {
            restoreFocus(to: snapshot.focusOwner)
        }
    }

    /// A tool window key while maximized: restores the layout, then shows and focuses the tool window. The Terminal key
    /// keeps the terminal shown even when the restored layout had it hidden.
    func toggleWhileMaximized(_ toolWindow: ToolWindow) {
        restoreLayout(restoringFocus: false)
        showAndFocus(toolWindow)
    }

    /// The terminal panel's buttons (the editor strip's toggle, the header's Hide): one click hides the shown panel,
    /// whoever has the keyboard, which then goes to `focusFallback()`; from maximized the layout is restored first.
    /// One click shows and focuses the hidden panel, as its key does.
    func setTerminalPanelShown(_ isShown: Bool) {
        guard !isShown else {
            showAndFocus(.terminal)
            return
        }
        hide(.terminal)
        focusFallback()
    }

    /// Called from `init`: a project listed in `AppSettings.terminalMaximizedProjects` opens maximized, its restore
    /// layout being the stored one, with the terminal as the focus owner. One listed in `.editorMaximizedProjects`
    /// waits for its restored terminals (`pendingEditorMaximize`, `+EditorMaximize`).
    func openMaximizedIfRemembered() {
        guard let projectURL else {
            return
        }
        pendingEditorMaximize = store.value(for: AppSettings.editorMaximizedProjects).contains(projectURL)
        guard store.value(for: AppSettings.terminalMaximizedProjects).contains(projectURL) else {
            return
        }
        enterMaximized(replacing: TerminalMaximizeSnapshot(
            isSidebarVisible: isSidebarVisible,
            sidebarTab: sidebarTab,
            isTerminalVisible: isTerminalVisible,
            focusOwner: .terminal
        ))
        requestFocus(.terminal)
    }

    /// Focus after restoring: the owner when it is shown, else `focusFallback()` (the editor, else the terminal, else
    /// the shown sidebar tool window).
    private func restoreFocus(to owner: ToolWindow?) {
        if let owner, isVisible(owner) {
            requestFocus(owner)
            return
        }
        focusFallback()
    }

    /// Remembers `pane` as this window's maximized pane (`nil`: none) in `AppSettings.terminalMaximizedProjects` and
    /// `.editorMaximizedProjects`; the project is in at most one of them.
    func remember(_ pane: MaximizedPane?) {
        guard let projectURL else {
            return
        }
        let keys = [
            (AppSettings.terminalMaximizedProjects, pane == .terminal),
            (AppSettings.editorMaximizedProjects, pane == .editor),
        ]
        for (key, listed) in keys {
            let others = store.value(for: key).filter { $0 != projectURL }
            let projects = listed ? others + [projectURL] : others
            if projects != store.value(for: key) {
                store.set(projects, for: key)
            }
        }
    }
}
