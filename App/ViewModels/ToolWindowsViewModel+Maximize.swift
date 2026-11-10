import Foundation

/// Maximize Terminal (brief 42 A): the terminal panel takes the whole content area of the project window, and the same
/// toggle puts back the layout it replaced (`TerminalMaximizeSnapshot`: sidebar shown, its segment, terminal shown, the
/// focus owner). The shown / hidden keys and the pane sizes are never written by it, so restoring is exact and other
/// windows are unaffected. The project is remembered in `AppSettings.terminalMaximizedProjects` across relaunch.
///
/// Focus: maximizing asks the terminal for keyboard focus (its active tab); restoring gives it back to the tool window
/// or the editor that had it, or the terminal when that is gone. A tool window key while maximized restores the layout
/// and then shows and focuses that tool window (the Terminal key keeps the terminal shown).
extension ToolWindowsViewModel {
    /// The toggle (View > Tool Windows > Maximize Terminal, its key, the header button, a double click on the divider).
    func toggleTerminalMaximized() {
        if isTerminalMaximized {
            restoreLayout()
        } else {
            maximizeTerminal()
        }
    }

    /// Shows the terminal alone and focuses it; nothing when it is maximized already.
    func maximizeTerminal() {
        guard !isTerminalMaximized else {
            return
        }
        enterMaximized(replacing: TerminalMaximizeSnapshot(
            isSidebarVisible: isSidebarVisible,
            sidebarTab: sidebarTab,
            isTerminalVisible: isTerminalVisible,
            focusOwner: focusedToolWindow
        ))
        rememberMaximized(true)
        requestFocus(.terminal)
    }

    /// Puts the layout maximizing replaced back; with `restoringFocus`, focus goes back to its owner as well (an
    /// action that restores before acting moves focus itself). Nothing when the terminal is not maximized.
    func restoreLayout(restoringFocus: Bool = true) {
        guard let snapshot = leaveMaximized() else {
            return
        }
        rememberMaximized(false)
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

    /// Called from `init`: a project listed in `AppSettings.terminalMaximizedProjects` opens maximized, its restore
    /// layout being the stored one, with the terminal as the focus owner.
    func openMaximizedIfRemembered() {
        guard let projectURL, store.value(for: AppSettings.terminalMaximizedProjects).contains(projectURL) else {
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

    /// Focus after restoring: the owner when it is shown, else the editor, else the terminal (when shown).
    private func restoreFocus(to owner: ToolWindow?) {
        if let owner, isVisible(owner) {
            requestFocus(owner)
            return
        }
        if owner == nil || !isTerminalVisible, focusEditor() {
            return
        }
        if isTerminalVisible {
            requestFocus(.terminal)
        }
    }

    /// Adds this window's project to, or removes it from, `AppSettings.terminalMaximizedProjects`.
    private func rememberMaximized(_ maximized: Bool) {
        guard let projectURL else {
            return
        }
        var projects = store.value(for: AppSettings.terminalMaximizedProjects).filter { $0 != projectURL }
        if maximized {
            projects.append(projectURL)
        }
        store.set(projects, for: AppSettings.terminalMaximizedProjects)
    }
}
