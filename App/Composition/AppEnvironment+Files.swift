import Foundation
import os

/// The composition root's single-file open (FR-PRJ-11): File > Open File… and files from the system go through one
/// `FileOpenRouter`; folders from the system still go to `openFolders(_:)`.
extension AppEnvironment {
    /// The router over the real file panel and file checks. It is told when the registry makes a workspace, after
    /// whatever was already told (the coordinator's pending tab): the registry has one hook, so it is chained.
    static func fileOpenRouter(
        windows: ProjectWindowsModel,
        picker: ProjectPickerViewModel,
        registry: WorkspaceRegistry,
        router: ProjectWindowRouter,
        logger: Logger
    ) -> FileOpenRouter {
        let files = FileOpenRouter(
            windows: windows,
            opener: picker,
            workspaces: registry,
            router: router,
            inspector: FileManagerOpenedFileInspector(homeDirectory: FileManager.default.homeDirectoryForCurrentUser),
            picker: OpenPanelFilePicker(),
            logger: logger
        )
        let earlier = registry.onWorkspaceCreated
        registry.onWorkspaceCreated = { [weak files] url in
            earlier?(url)
            files?.workspaceCreated(url)
        }
        return files
    }

    /// What Finder's "Open With", the Dock icon or `open -a` handed over (`KiteAppDelegate`): folders as projects, then
    /// files, each in the project holding it or else in its own (`OutsideFilePlacement.ownProject`).
    func openSystemItems(_ items: OpenedItems) async {
        if !items.folders.isEmpty {
            await openFolders(items.folders)
        }
        if !items.files.isEmpty {
            await fileOpener.open(items.files, presenter: nil, outside: .ownProject)
        }
    }

    /// Opens what is dropped on a window (FR-PRJ-15).
    static func droppedItemsOpener(
        windows: ProjectWindowsModel,
        picker: ProjectPickerViewModel,
        registry: WorkspaceRegistry,
        router: ProjectWindowRouter,
        files: FileOpenRouter
    ) -> DroppedItemsOpener {
        let folders = SystemFolderOpener(windows: windows, picker: picker, workspaces: registry, router: router)
        return DroppedItemsOpener(
            classifier: FileManagerOpenedItemClassifier(), windows: windows, picker: picker, files: files
        ) { urls in
            await folders.open(urls)
        }
    }
}
