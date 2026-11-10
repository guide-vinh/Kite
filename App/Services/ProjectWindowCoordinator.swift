import Foundation

/// The rail's `ProjectWindowSwitching` once a window holds several projects (brief 42c): switching to a project makes
/// it the active project of its window, then brings that window forward (`fronting`, the AppKit switcher; the same
/// window stays where it is). Close Project on a window's only project closes the window as its close button does;
/// on one of several, it asks that project alone (running terminal jobs, unsaved changes, shown in it), then takes it
/// out of the window, whose next project is shown, and closes its workspace.
@MainActor
final class ProjectWindowCoordinator: ProjectWindowSwitching {
    private let windows: ProjectWindowsModel
    private let workspaces: WorkspaceRegistry
    private let fronting: any ProjectWindowSwitching
    /// Called after a project left its window and its workspace closed (rail, switcher and window map clean-up).
    var didCloseProject: (@MainActor (URL) -> Void)?

    init(windows: ProjectWindowsModel, workspaces: WorkspaceRegistry, fronting: any ProjectWindowSwitching) {
        self.windows = windows
        self.workspaces = workspaces
        self.fronting = fronting
    }

    func bringForward(_ target: URL, matchingFrameOf source: URL) {
        if let id = windows.window(containing: target) {
            windows.activate(target, in: id)
        }
        fronting.bringForward(target, matchingFrameOf: source)
    }

    func requestClose(_ url: URL) {
        guard let id = windows.window(containing: url), windows.projects(in: id).count > 1 else {
            fronting.requestClose(url)
            return
        }
        guard let workspace = workspaces.existingWorkspace(for: url) else {
            finishClosing(url)
            return
        }
        windows.activate(url, in: id) // Its questions show in its own view.
        let finish: @MainActor () -> Void = { [weak self] in
            self?.finishClosing(url)
        }
        if workspace.shouldCloseWindow(scope: .project, finish) {
            finish()
        }
    }

    private func finishClosing(_ url: URL) {
        windows.removeProject(url)
        workspaces.close(url)
        didCloseProject?(url)
    }
}
