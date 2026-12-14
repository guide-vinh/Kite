import Foundation

/// Opens what was dropped on a window (FR-PRJ-15), files through `FileOpenRouter`, folders as projects. Nothing is
/// copied
/// or moved.
@MainActor
final class DroppedItemsOpener {
    private let classifier: any OpenedItemClassifying
    private let windows: ProjectWindowsModel
    private let picker: ProjectPickerViewModel
    private let files: FileOpenRouter
    private let openFolders: @MainActor ([URL]) async -> Void

    /// `openFolders`: opens folders as the system's are (`SystemFolderOpener`).
    init(
        classifier: any OpenedItemClassifying, windows: ProjectWindowsModel, picker: ProjectPickerViewModel,
        files: FileOpenRouter, openFolders: @escaping @MainActor ([URL]) async -> Void
    ) {
        self.classifier = classifier
        self.windows = windows
        self.picker = picker
        self.files = files
        self.openFolders = openFolders
    }

    /// Dropped on editor pane `pane` of `project`: the files open there, the last one active, then each folder opens as
    /// a
    /// project. The window dropped on counts as the current one, also when Kite was in the background: folders join it
    /// and errors show in it.
    func open(_ urls: [URL], in project: URL, pane: EditorPane) async {
        let items = await classifier.classify(urls)
        if let window = windows.window(containing: project) {
            windows.windowBecameKey(window)
        }
        await files.open(items.files, droppedOn: project, pane: pane)
        if !items.folders.isEmpty {
            await openFolders(items.folders)
        }
    }

    /// Dropped on Welcome: each folder opens as with Open Folder…, each file in the open project that holds it, else in
    /// its own project (`OutsideFilePlacement.ownProject`, as from Finder). Errors show in the Welcome banner.
    func openOnWelcome(_ urls: [URL], presenter: any ProjectPresenting) async {
        let items = await classifier.classify(urls)
        for folder in items.folders {
            if let project = await picker.openDropped([folder]).project {
                presenter.present(project)
            }
        }
        if !items.files.isEmpty {
            await files.open(items.files, presenter: presenter, outside: .ownProject)
        }
    }
}
