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
    /// Staging and discarding in the Changes panel.
    let changes: GitChangesViewModel
    /// The branch popup (the branch button, ⌃⇧`, Git > Branches…).
    let branchPopup: BranchPopupViewModel
    let detail: FileDetailViewModel
    /// The main area's editor tabs (the open files, the active one).
    let editorTabs: EditorTabsViewModel
    /// The Save / Don't Save / Cancel question of this window.
    let unsavedChanges: UnsavedChangesPrompter
    /// Real file icons of the tree, the change rows and the Get Info block.
    let icons: FileIconStore
    /// The terminal tabs of this workspace's bottom panel.
    let terminal: TerminalTabsViewModel
    /// The context menu actions of the file tree and the Changes rows (name sheet, Trash confirmation).
    let actions: FileTreeActionsViewModel
    let errors: WorkspaceErrorReporter
    /// App-wide settings errors, shown in this window's banner when `errors` has none.
    let settingsErrors: SettingsErrorCenter
    /// The Quick Open index of this project (built after the tree's first listing).
    let fileIndex: ProjectIndexController
    /// Quick Open: Search Everywhere's Files tab (Go to File) and the Recent Files card.
    let quickOpen: QuickOpenViewModel
    /// Search Everywhere's card (double-⇧, Go to File, Find Action).
    let searchEverywhere: SearchEverywhereViewModel
    /// Go to Line's card.
    let goToLine = GoToLineViewModel()
    /// Find in Files (⇧⌘F): the query, its options and the results the popup shows.
    let findInFiles: FindInFilesViewModel
    /// The Find in Files popup (⇧⌘F, ⌘3, Search Everywhere's "Find in Files: …" row) with its preview.
    let findPopup: FindInFilesPopupViewModel
    /// The Files, Changes and Terminal tool windows: shown / hidden, focus, their keys.
    let toolWindows: ToolWindowsViewModel
    /// The URL selected in the file tree or the Changes list (also moved to an activated editor tab's file).
    private(set) var selection: URL?

    @ObservationIgnored let environmentLoader: ShellEnvironmentLoader
    @ObservationIgnored let services: WorkspaceServices
    @ObservationIgnored private(set) var gitServices: GitServices?
    /// The repository root the git panel last reported (`nil`: not a repository, or not known yet).
    @ObservationIgnored private(set) var repositoryRoot: URL?
    /// A `start()` run is in progress; reset when it ends so the next appearance starts again.
    @ObservationIgnored private var isRunning = false
    /// The open started by the latest `select(_:)`: a double click waits for it, so the file opened by its first
    /// click is pinned instead of loaded a second time.
    @ObservationIgnored private(set) var lastSelectTask: Task<Void, Never>?
    /// Brings this workspace's window forward (deminiaturized, key and in front), set by the window's view
    /// (`ProjectWindowObserver`); `nil` without a window. Keeps AppKit out of the view model.
    @ObservationIgnored var windowActivator: (@MainActor () -> Void)?
    /// Whether this workspace's window is the window with this identity (`ObjectIdentifier` of its `NSWindow`), set by
    /// the window's view; `nil` without a window. Double-⇧ finds the key window's workspace with it.
    @ObservationIgnored var hostsWindow: (@MainActor (ObjectIdentifier) -> Bool)?
    /// Closes the project switcher if it is shown in this workspace's window, set by the window's view; `nil` without
    /// one. The window's other cards call it as they open, so cards close each other.
    @ObservationIgnored var dismissProjectSwitcher: (@MainActor () -> Void)?

    init(
        project: Project,
        layout: WorkspaceLayoutViewModel,
        environmentLoader: ShellEnvironmentLoader,
        services: WorkspaceServices,
        terminal: TerminalTabsViewModel,
        searchEverywhere context: SearchEverywhereContext,
        settingsErrors: SettingsErrorCenter = SettingsErrorCenter()
    ) {
        self.project = project
        self.settingsErrors = settingsErrors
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
        changes = GitChangesViewModel(
            git: git, projectRoot: project.url, files: services.fileActions.fileOperations, errors: errors,
            logger: services.logger
        )
        branchPopup = BranchPopupViewModel(projectRoot: project.url, git: git, logger: services.logger)
        (fileIndex, quickOpen, findInFiles) = Self.makeSearch(project: project, services: services, errors: errors)
        findPopup = Self.makeFindPopup(find: findInFiles, project: project, services: services)
        searchEverywhere = SearchEverywhereViewModel(files: quickOpen, context: context)
        detail = FileDetailViewModel(provider: services.fileInfo, errors: errors, logger: services.logger)
        unsavedChanges = UnsavedChangesPrompter()
        editorTabs = EditorTabsViewModel(
            project: project.url, service: services.textFiles, settings: services.settings,
            appearance: terminal.appearance, detail: detail, prompter: unsavedChanges, errors: errors,
            logger: services.logger
        )
        icons = FileIconStore(provider: services.fileIcons)
        toolWindows = ToolWindowsViewModel(store: services.settings)
        actions = FileTreeActionsViewModel(
            projectRoot: project.url, tree: tree, terminal: terminal,
            services: services.fileActions, errors: errors, logger: services.logger
        )
        connectSelection()
        connectEditorTabs()
        connectSearch()
        connectEditorActions()
        connectToolWindows()
    }

    var projectName: String {
        project.name
    }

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

    /// Dismisses the message `errorMessage` currently shows.
    func dismissError() {
        if errors.message != nil {
            errors.dismiss()
        } else {
            settingsErrors.dismiss()
        }
    }

    /// Starts the workspace: watches the project, lists the root, restores the editor tabs (first run only) and
    /// connects the version control panel once the shell environment is ready. Runs until the calling task is
    /// cancelled (the view disappears), which ends the file event stream. A later call (the window reopened) starts
    /// again: a new stream, the root listed again and a status refresh, reusing the services connected by the first
    /// run. A call while a run is in progress returns at once.
    func start() async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        let events = startWatching()
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await self.tree.loadRoot()
                await self.startIndexing()
            }
            group.addTask { await self.editorTabs.restore() }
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
        fileIndex.apply(event) // Queued off the main actor; the tree does not wait for it.
        await tree.handle(event)
        await editorTabs.handle(event)
    }

    /// The app became active: changes made while it was in the background are picked up (version control status
    /// and the files open in the editor tabs). Returns the tabs' check (awaited by tests).
    @discardableResult
    func applicationDidBecomeActive() -> Task<Void, Never> {
        git.requestRefresh()
        return Task { [editorTabs] in
            await editorTabs.checkDiskOfAllTabs()
        }
    }

    /// Selects `url` (file tree or Changes list) and shows it in the main area: opens it like a single click
    /// (`EditorTabsViewModel.openFromSelection`: a permanent tab, or the preview tab when that setting is on; an
    /// already open file is only activated), or a folder's Get Info. `nil` keeps the tabs. Returns the task (awaited
    /// by tests).
    @discardableResult
    func select(_ url: URL?) -> Task<Void, Never> {
        selection = url
        let task = Task { [editorTabs] in
            guard let url else {
                await editorTabs.selectionCleared()
                return
            }
            await editorTabs.openFromSelection(url)
        }
        lastSelectTask = task
        return task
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

    /// A quit question is about to be asked in this window: brings it forward (`windowActivator`).
    func bringWindowForward() {
        windowActivator?()
    }

    // MARK: Private

    /// Wires the version control panel's repository root and the selection shared by the tree, the Changes list,
    /// the file actions and the editor tabs (called once from `init`).
    private func connectSelection() {
        git.onRepositoryRootChange = { [weak self] root in
            await self?.repositoryRootChanged(root)
        }
        actions.onSelect = { [weak self] url in
            self?.select(url)
        }
        changes.onOpen = { [weak self] url in
            self?.select(url)
        }
        changes.makeRoomForCard = { [weak self] in
            self?.makeRoomForDiscardCard() ?? false
        }
        actions.currentSelection = { [weak self] in
            self?.selection
        }
        editorTabs.onActivate = { [weak self] url in
            self?.selection = url
        }
        editorTabs.currentSelection = { [weak self] in
            self?.selection
        }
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
        guard let gitServices = await resolveGitServices() else { return }
        git.attach(gitServices.status) // Ignored when already attached.
        branchPopup.attach(gitServices.branches)
        changes.attach(gitServices)
    }

    /// The git services, built once the shell environment is ready (by the first caller: the git panel or the
    /// Quick Open index).
    func resolveGitServices() async -> GitServices? {
        await environmentLoader.load()
        if let gitServices {
            return gitServices
        }
        guard case let .ready(environment) = environmentLoader.state else { return nil }
        let gitServices = services.makeGitServices(environment)
        self.gitServices = gitServices
        return gitServices
    }

    private func repositoryRootChanged(_ root: URL?) async {
        repositoryRoot = root
        guard let root, let gitServices else {
            await tree.setRepository(nil)
            return
        }
        await tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: gitServices.ignore))
    }
}
