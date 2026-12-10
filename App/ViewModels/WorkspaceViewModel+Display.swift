import Foundation

/// What the project window's chrome shows of the workspace: the window title, the error banner's message (and its
/// dismissal) and the sidebar header's branch line.
extension WorkspaceViewModel {
    /// The window title: "<file> — <project>" while an editor tab is active, otherwise the project name.
    var windowTitle: String {
        guard let fileName = editorTabs.activeTab?.fileName else {
            return projectName
        }
        return String(localized: "editor.window.title", defaultValue: "\(fileName) — \(projectName)", table: "Editor")
    }

    /// The banner message: the latest error from the tree, git panel, file details or watcher; otherwise the latest
    /// settings error.
    var errorMessage: String? {
        errors.message ?? settingsErrors.message
    }

    /// The sidebar header's branch line: branch and ahead/behind, detached or unborn HEAD, a merge or rebase in
    /// progress, or "Not a git repository"; `nil` (an empty line) while the status is not known.
    var branchLine: SidebarBranchLine? {
        SidebarBranchLine(state: git.state)
    }

    /// The branch line in `locale`'s language (the view's `\.locale`, UX2-30: built with the system's language, "Not
    /// a git repository" stayed English in a Vietnamese window).
    func branchLine(locale: Locale) -> SidebarBranchLine? {
        SidebarBranchLine(state: git.state, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    /// Dismisses the message `errorMessage` currently shows.
    func dismissError() {
        if errors.message != nil {
            errors.dismiss()
        } else {
            settingsErrors.dismiss()
        }
    }
}
