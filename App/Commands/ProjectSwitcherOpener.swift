import AppKit

/// Window > Switch Project… (⌃⌘P): opens the project switcher in the key project window, and closes it when it is
/// already there. Like `SearchEverywhereOpener` it never opens over a dialog: not while an app-modal window runs, nor
/// while the key window has a sheet or is not `workspace`'s window (a sheet is itself the key window), nor while the
/// branch popup's stash runs, whose card stays until it ends. The overflowing rail's "+N" opens it through the same
/// checks (`present(in:presenter:)`, review A m5), but never closes it.
@MainActor
struct ProjectSwitcherOpener {
    let switcher: ProjectSwitcherViewModel
    /// `NSApp.keyWindow` in the app.
    let keyWindow: @MainActor () -> NSWindow?
    /// `NSApp.modalWindow` in the app.
    let modalWindow: @MainActor () -> NSWindow?

    /// Returns whether the card changed.
    @discardableResult
    func toggle(in workspace: WorkspaceViewModel, presenter: any ProjectPresenting) -> Bool {
        guard isFront(workspace) else {
            return false
        }
        if switcher.isPresented(in: workspace.project.url) {
            switcher.dismiss()
            return true
        }
        return open(in: workspace, presenter: presenter)
    }

    /// Opens the switcher (the rail's "+N"); an open switcher stays. Returns whether it opened.
    @discardableResult
    func present(in workspace: WorkspaceViewModel, presenter: any ProjectPresenting) -> Bool {
        guard isFront(workspace), !switcher.isPresented(in: workspace.project.url) else {
            return false
        }
        return open(in: workspace, presenter: presenter)
    }

    /// No app-modal window, no sheet, and the key window is `workspace`'s.
    private func isFront(_ workspace: WorkspaceViewModel) -> Bool {
        guard modalWindow() == nil, let window = keyWindow(), window.attachedSheet == nil else {
            return false
        }
        return workspace.hostsWindow?(ObjectIdentifier(window)) == true
    }

    private func open(in workspace: WorkspaceViewModel, presenter: any ProjectPresenting) -> Bool {
        guard !workspace.branchPopup.isRunning else {
            return false
        }
        switcher.present(workspace.projectSwitcherContext(presenter: presenter))
        return true
    }
}
