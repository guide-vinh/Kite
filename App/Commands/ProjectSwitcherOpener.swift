import AppKit

/// Window > Switch Project… (⌃⌘P): opens the project switcher in the key project window, and closes it when it is
/// already there. Like `SearchEverywhereOpener` it never opens over a dialog: not while an app-modal window runs, nor
/// while the key window has a sheet or is not `workspace`'s window (a sheet is itself the key window), nor while the
/// branch popup's stash runs, whose card stays until it ends.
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
        guard modalWindow() == nil, let window = keyWindow(), window.attachedSheet == nil,
              workspace.hostsWindow?(ObjectIdentifier(window)) == true
        else {
            return false
        }
        if switcher.isPresented(in: workspace.project.url) {
            switcher.dismiss()
            return true
        }
        guard !workspace.branchPopup.isRunning else {
            return false
        }
        switcher.present(workspace.projectSwitcherContext(presenter: presenter))
        return true
    }
}
