import Foundation

/// Folders that come from the system (dropped on the Dock icon, `open -a`; `KiteAppDelegate`): first waits for the
/// launch restore (`ProjectWindowsModel.restoreIfNeeded()`), so at a cold launch a folder joins the restored window as
/// "Open projects in: current window" says instead of getting a window of its own. Then each folder is validated as
/// Open Folder… does (errors in the current window's banner, else the Welcome banner) and goes where the router puts
/// it.
@MainActor
struct SystemFolderOpener {
    let windows: ProjectWindowsModel
    let picker: ProjectPickerViewModel
    let workspaces: WorkspaceRegistry
    let router: ProjectWindowRouter

    func open(_ urls: [URL]) async {
        await windows.restoreIfNeeded()
        for url in urls where url.isFileURL {
            let current = windows.currentWindow.flatMap(windows.activeProject(in:))
            let errors = current.flatMap(workspaces.existingWorkspace(for:))?.errors
            if let project = await picker.open(url, reportingTo: errors) {
                router.placeFromSystem(project.url)
            }
        }
    }
}
