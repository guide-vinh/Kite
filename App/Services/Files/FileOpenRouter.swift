import Foundation
import os

/// Opens single files (FR-PRJ-11): File > Open File… and files from the system (dropped on the Dock icon,
/// `open -a Kite <file>`; `KiteAppDelegate`). First waits for the launch restore
/// (`ProjectWindowsModel.restoreIfNeeded()`) as `SystemFolderOpener` does, then each file in turn (the last one ends
/// active):
/// 1. inside an open project of any window (nested roots: the deepest wins): that project becomes the active project
///    of its window, the window comes forward (`ProjectWindowRouter`), and the file opens in a permanent tab with the
///    tree revealing it (`WorkspaceViewModel.revealInTree`), as a tree double click;
/// 2. otherwise, with a project window on screen and `OutsideFilePlacement.currentProject` (File > Open File…): a
///    permanent tab in the current window's active project (at a cold launch the restored window still awaiting its
///    view); the tree selection stays;
/// 3. otherwise (no project window, or `.ownProject` from the system): its project folder (`OpenedFile.projectFolder`:
///    its git working tree's root, else its folder) opens as a project the normal way (validation, recents, "Open
///    projects in"), then the file in a permanent tab of it — unless that folder is the home folder, a volume root or
///    `/`, which is refused. The next files of the same project then match case 1, so several files from one
///    repository open one project.
/// The remembered tabs of the project are restored before the file opens (`EditorTabsViewModel.restore()` waits for
/// a run in progress), and a maximized terminal is restored (`WorkspaceViewModel.openPermanently`). A project whose
/// workspace does not exist yet (its window is still opening) gets the file once the registry makes it
/// (`workspaceCreated(_:)`). Errors go to the current project window's banner, else the Welcome banner.
@MainActor
final class FileOpenRouter {
    private let windows: ProjectWindowsModel
    private let opener: any ProjectFolderOpening
    private let workspaces: WorkspaceRegistry
    private let router: ProjectWindowRouter
    private let inspector: any OpenedFileInspecting
    private let picker: any FilePicking
    private let logger: Logger
    /// Files waiting for their project's workspace, by canonical project URL, in open order.
    private(set) var pending: [URL: [FileOpenDelivery]] = [:]

    init(
        windows: ProjectWindowsModel,
        opener: any ProjectFolderOpening,
        workspaces: WorkspaceRegistry,
        router: ProjectWindowRouter,
        inspector: any OpenedFileInspecting,
        picker: any FilePicking,
        logger: Logger
    ) {
        self.windows = windows
        self.opener = opener
        self.workspaces = workspaces
        self.router = router
        self.inspector = inspector
        self.picker = picker
        self.logger = logger
    }

    /// File > Open File…: asks for files (cancel: nothing) and opens them. `presenter`: the calling scene's
    /// (`ProjectWindowPresenter`), which opens new windows.
    func openFromPicker(presenter: (any ProjectPresenting)?) async {
        let urls = await picker.pickFiles()
        guard !urls.isEmpty else {
            return
        }
        await open(urls, presenter: presenter, outside: .currentProject)
    }

    /// Opens `urls` in turn as described above. `presenter`: `nil` from outside a view (the system), which shows
    /// windows through `ProjectWindowRouter.placeFromSystem`. `outside`: where a file no open project holds goes.
    func open(
        _ urls: [URL], presenter: (any ProjectPresenting)?, outside: OutsideFilePlacement = .currentProject
    ) async {
        await windows.restoreIfNeeded()
        for url in urls {
            await open(url, presenter: presenter, outside: outside)
        }
    }

    /// Opens `urls` in turn in `project`, in the editor pane they were dropped on (`DroppedItemsOpener`), also a file
    /// of another open project: the person chose the place.
    func open(_ urls: [URL], droppedOn project: URL, pane: EditorPane) async {
        for url in urls {
            guard let file = await inspect(url) else { continue }
            let isInside = ProjectRootMatch.deepest(containing: file.url, among: [project]) != nil
            await deliver(FileOpenDelivery(file: file.url, selects: isInside, pane: pane), to: project, presenter: nil)
        }
    }

    /// The registry made the workspace of `url`: the files waiting for it open there, in order. Returns that work
    /// (awaited by tests), or `nil` when nothing waited.
    @discardableResult
    func workspaceCreated(_ url: URL) -> Task<Void, Never>? {
        guard let deliveries = pending[url], let workspace = workspaces.existingWorkspace(for: url) else {
            return nil
        }
        pending[url] = nil
        return Task {
            for delivery in deliveries {
                await Self.show(delivery, in: workspace)
            }
        }
    }

    // MARK: Private

    /// The file at `url`, or `nil` after a reported error.
    private func inspect(_ url: URL) async -> OpenedFile? {
        do throws(FileOpenError) {
            return try await inspector.inspect(url)
        } catch {
            logger.error("Could not open file \(url.path(percentEncoded: false), privacy: .private)")
            report(error)
            return nil
        }
    }

    private func open(_ url: URL, presenter: (any ProjectPresenting)?, outside: OutsideFilePlacement) async {
        guard let file = await inspect(url) else { return }
        let roots = windows.records.flatMap(\.projects)
        if let root = ProjectRootMatch.deepest(containing: file.url, among: roots) {
            await deliver(FileOpenDelivery(file: file.url, selects: true), to: root, presenter: presenter)
        } else if outside == .currentProject,
                  let current = windows.currentWindow ?? windows.restoredWindowAwaitingView,
                  let active = windows.activeProject(in: current)
        {
            await deliver(FileOpenDelivery(file: file.url, selects: false), to: active, presenter: presenter)
        } else {
            await openInItsFolder(file, presenter: presenter)
        }
    }

    /// Case 3: its project folder opens as a project unless it is too broad.
    private func openInItsFolder(_ file: OpenedFile, presenter: (any ProjectPresenting)?) async {
        guard !file.isProjectFolderTooBroad else {
            logger.info("A file's folder is too broad to open as a project; not opened")
            report(.needsProject(path: file.url.path(percentEncoded: false)))
            return
        }
        guard let project = await opener.open(file.projectFolder, reportingTo: nil) else {
            return // The folder's error is shown in the Welcome banner.
        }
        await deliver(FileOpenDelivery(file: file.url, selects: true), to: project.url, presenter: presenter)
    }

    /// Brings `root` forward in its window (or opens the window), then shows the file in its workspace, or keeps it
    /// for `workspaceCreated(_:)` while the workspace does not exist yet.
    private func deliver(_ delivery: FileOpenDelivery, to root: URL, presenter: (any ProjectPresenting)?) async {
        if let presenter {
            presenter.present(Project(url: root))
        } else {
            router.placeFromSystem(root)
        }
        guard let workspace = workspaces.existingWorkspace(for: root) else {
            pending[root, default: []].append(delivery)
            return
        }
        await Self.show(delivery, in: workspace)
    }

    /// The remembered tabs first, then the file in a permanent tab (a tree double click when it `selects`; the tree
    /// then reveals it: its folders expanded, its row selected and scrolled into view; otherwise the selection moves to
    /// the file, which has no row, so no row stays selected).
    private static func show(_ delivery: FileOpenDelivery, in workspace: WorkspaceViewModel) async {
        await workspace.editorTabs.restore()
        if delivery.selects {
            await workspace.revealInTree(delivery.file)
        }
        if let pane = delivery.pane {
            await workspace.editorTabs.focus(pane)
        }
        await workspace.openPermanently(delivery.file).value
        if !delivery.selects {
            workspace.selectionFollows(delivery.file)
        }
        await workspace.editorTabs.moveActiveTab(showing: delivery.file, to: delivery.pane)
    }

    private func report(_ error: FileOpenError) {
        let current = windows.currentWindow.flatMap(windows.activeProject(in:))
        if let errors = current.flatMap(workspaces.existingWorkspace(for:))?.errors {
            errors.report(error)
        } else {
            opener.report(.file(error))
        }
    }
}
