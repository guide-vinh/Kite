import CoreKit
import Foundation
import Observation
import os

/// State of the workspace window for one opened project: the file tree, the git panel, the selection's details
/// and the one error banner. Owns the project's single file system event stream and fans it out.
@MainActor
@Observable
final class WorkspaceViewModel {
    let project: Project
    /// Pane sizes; shared by all workspaces because they are app-wide settings.
    let layout: WorkspaceLayoutViewModel
    let tree: FileTreeViewModel
    let git: GitPanelViewModel
    let detail: FileDetailViewModel
    /// The main area's editor (the open text file).
    let editor: EditorViewModel
    /// The Save / Don't Save / Cancel question of this window.
    let unsavedChanges: UnsavedChangesPrompter
    /// Real file icons of the tree, the change rows and the Get Info block.
    let icons: FileIconStore
    /// The terminal tabs of this workspace's bottom panel.
    let terminal: TerminalTabsViewModel
    /// The context menu actions of the file tree and the Changes rows (name sheet, Trash confirmation).
    let actions: FileTreeActionsViewModel
    let errors: WorkspaceErrorReporter
    var sidebarTab: SidebarTab = .files
    /// The URL selected in the file tree or the Changes list.
    private(set) var selection: URL?

    @ObservationIgnored private let environmentLoader: ShellEnvironmentLoader
    @ObservationIgnored private let services: WorkspaceServices
    @ObservationIgnored private var gitServices: GitServices?
    /// A `start()` run is in progress; reset when it ends so the next appearance starts again.
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private let documents: EditorSelectionFlow
    /// The selection the main area last finished showing; a cancelled switch puts the selection back to it.
    @ObservationIgnored private var shownSelection: URL?

    init(
        project: Project,
        layout: WorkspaceLayoutViewModel,
        environmentLoader: ShellEnvironmentLoader,
        services: WorkspaceServices,
        terminal: TerminalTabsViewModel
    ) {
        self.project = project
        self.layout = layout
        self.environmentLoader = environmentLoader
        self.services = services
        self.terminal = terminal
        let errors = WorkspaceErrorReporter()
        self.errors = errors
        tree = FileTreeViewModel(
            root: project.url, lister: services.lister, store: services.settings,
            errors: errors, logger: services.logger
        )
        git = GitPanelViewModel(projectRoot: project.url, errors: errors, logger: services.logger)
        detail = FileDetailViewModel(provider: services.fileInfo, errors: errors, logger: services.logger)
        editor = EditorViewModel(
            service: services.textFiles, settings: services.settings, errors: errors, logger: services.logger
        )
        unsavedChanges = UnsavedChangesPrompter()
        documents = EditorSelectionFlow(editor: editor, detail: detail, prompter: unsavedChanges)
        icons = FileIconStore(provider: services.fileIcons)
        actions = FileTreeActionsViewModel(
            projectRoot: project.url, tree: tree, terminal: terminal,
            services: services.fileActions, errors: errors, logger: services.logger
        )
        git.onRepositoryRootChange = { [weak self] root in
            await self?.repositoryRootChanged(root)
        }
        connectActions()
    }

    var projectName: String {
        project.name
    }

    /// The window title: "<file> — <project>" while a file is open in the editor, otherwise the project name.
    var windowTitle: String {
        guard let fileName = editor.fileName else {
            return projectName
        }
        return String(localized: "editor.window.title", defaultValue: "\(fileName) — \(projectName)", table: "Editor")
    }

    /// The banner message: the latest error from the tree, git panel, file details or watcher.
    var errorMessage: String? {
        errors.message
    }

    /// Title of the sidebar's "Changes" tab, with the number of changed files when there are any.
    var changesTabTitle: String {
        ChangesTabTitle.text(count: git.changedFileCount)
    }

    /// The terminal strip's branch accessory: branch and ahead/behind, detached or unborn HEAD; `nil` (hidden)
    /// without a repository status.
    var branchAccessory: BranchAccessory? {
        BranchAccessory(state: git.state)
    }

    func dismissError() {
        errors.dismiss()
    }

    /// Starts the workspace: watches the project, lists the root, and connects the version control panel once
    /// the shell environment is ready. Runs until the calling task is cancelled (the view disappears), which ends
    /// the file event stream. A later call (the window reopened) starts again: a new stream, the root listed again
    /// and a status refresh, reusing the services connected by the first run. A call while a run is in progress
    /// returns at once.
    func start() async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        let events = startWatching()
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.tree.loadRoot() }
            group.addTask { await self.connectGit() }
            if let events {
                group.addTask { await self.consume(events) }
            }
        }
    }

    /// Applies one file system event: the git panel refreshes on any change (including changes at the repository
    /// root when `.git` is a file), the tree lists again only the affected loaded folders.
    func handle(_ event: FileChangeEvent) async {
        git.requestRefresh()
        await tree.handle(event)
        await editor.handle(event)
    }

    /// The app became active: changes made while it was in the background are picked up (version control status
    /// and the file open in the editor). Returns the editor's check (awaited by tests).
    @discardableResult
    func applicationDidBecomeActive() -> Task<Void, Never> {
        git.requestRefresh()
        return Task { [editor] in
            await editor.checkDisk()
        }
    }

    /// Selects `url` (file tree or Changes list) and shows it in the main area. If the open document has unsaved
    /// changes, asks first; Cancel (or a failed save) keeps the document and puts the selection back. Returns the
    /// task (awaited by tests).
    @discardableResult
    func select(_ url: URL?) -> Task<Void, Never> {
        selection = url
        return Task { [weak self, documents] in
            let opened = await documents.open(url)
            guard let self else { return }
            if opened {
                shownSelection = url
            } else if selection == url {
                selection = shownSelection
            }
        }
    }

    /// Asks Save / Don't Save / Cancel when the open document has unsaved changes (window close, quit). Returns
    /// whether closing may go on.
    func confirmLeaving(_ reason: UnsavedChangesPrompt.Reason) async -> Bool {
        await documents.confirmLeaving(reason)
    }

    /// The project window is about to close. Without unsaved changes and without running terminal sessions it may
    /// close at once (`true`). Otherwise it stays open (`false`): the terminal tabs are probed and, if any runs more
    /// than its idle shell, Terminate / Cancel is asked first; then, if the editor is (still) dirty, Save / Don't Save
    /// / Cancel. `close` runs once every question allowed it (an idle-shell-only window closes without a question).
    func shouldCloseWindow(_ close: @escaping @MainActor () -> Void) -> Bool {
        guard editor.isDirty || terminal.hasRunningSessions else {
            return true
        }
        Task { [documents, editor, terminal] in
            guard await terminal.confirmTermination(scope: .window) else {
                return
            }
            if editor.isDirty, await !documents.confirmLeaving(.closeWindow) {
                return
            }
            close()
        }
        return false
    }

    /// Writes pending pane sizes; called when the workspace disappears or the app terminates.
    func saveLayout() {
        layout.saveNow()
    }

    /// The workspace is going away (another project opened, or the app terminates): saves pane sizes and ends
    /// every terminal session.
    func close() {
        saveLayout()
        terminal.terminateAll()
    }

    // MARK: Private

    /// The file actions select through this workspace, and the open document follows a rename or a trash of its
    /// file (or of a folder containing it).
    private func connectActions() {
        actions.onSelect = { [weak self] url in
            self?.select(url)
        }
        actions.currentSelection = { [weak self] in
            self?.selection
        }
        actions.onItemRenamed = { [weak self] old, new in
            self?.itemRenamed(from: old, to: new)
        }
        actions.confirmTrashingItem = { [weak self] item in
            await self?.confirmTrashing(item) ?? true
        }
        actions.onItemTrashed = { [weak self] item in
            self?.editor.documentTrashed(item)
        }
    }

    /// Rebases the open document and the last shown selection, so the renamed file stays open without asking.
    private func itemRenamed(from old: URL, to new: URL) {
        editor.documentMoved(from: old, to: new)
        if let shown = shownSelection, let moved = MovedURL.rebased(shown, from: old, to: new) {
            shownSelection = moved
        }
    }

    /// Before `item` goes to the Trash: Save / Don't Save / Cancel when it is or contains the open dirty document.
    private func confirmTrashing(_ item: URL) async -> Bool {
        guard editor.isDirty, editor.documentIsInside(item) else {
            return true
        }
        return await documents.confirmLeaving(.moveToTrash)
    }

    private func startWatching() -> AsyncStream<FileChangeEvent>? {
        do throws(FileSystemError) {
            return try services.watcher.events(for: project.url, debounce: Timing.fileEventDebounce)
        } catch {
            services.logger.error("File watching could not start; the tree works without live updates")
            errors.report(error)
            return nil
        }
    }

    private func consume(_ events: AsyncStream<FileChangeEvent>) async {
        for await event in events {
            await handle(event)
        }
    }

    private func connectGit() async {
        guard gitServices == nil else {
            git.requestRefresh() // Restarted: pick up changes made while the window was closed.
            return
        }
        await environmentLoader.load()
        guard case let .ready(environment) = environmentLoader.state else { return }
        let gitServices = services.makeGitServices(environment)
        self.gitServices = gitServices
        git.attach(gitServices.status)
    }

    private func repositoryRootChanged(_ root: URL?) async {
        guard let root, let gitServices else {
            await tree.setRepository(nil)
            return
        }
        await tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: gitServices.ignore))
    }
}
