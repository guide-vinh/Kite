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
    /// The commit area of the Changes panel.
    let commit: CommitViewModel
    /// "This session" in the Changes panel (G2): what the AI session changed.
    let sessionChanges: SessionChangesViewModel
    /// "Against <base>" in a linked worktree (G5-C).
    let baseChanges: BaseChangesViewModel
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
    /// The sessions board's card in this window (G3, form B prototype).
    let sessionsBoardCard = SessionsBoardCardViewModel()
    /// Find in Files (⇧⌘F): the query, its options and the results the popup shows.
    let findInFiles: FindInFilesViewModel
    /// The Find in Files popup (⇧⌘F, ⌘3, Search Everywhere's "Find in Files: …" row) with its preview.
    let findPopup: FindInFilesPopupViewModel
    /// The Files, Changes and Terminal tool windows: shown / hidden, focus, their keys.
    let toolWindows: ToolWindowsViewModel
    /// A tool window key or ⌘T waiting for a running branch switch to end (`+CardYield`, UX1-18).
    let focusMoves = FocusMoveQueue()
    /// The part of this project's views that had the keyboard, kept across an in-window project switch (UX1-02).
    let focusMemory = WorkspaceFocusMemory()
    /// How the latest close questions ended, for a caller that waits (G5's Remove Worktree…).
    let closeAnswer = WorkspaceCloseAnswer()
    /// A tab dragged in or between the editor strip and the terminal panel's strip (`+TabDrag`, DRAGTABS).
    let tabDrag = TabStripDragState.watchingTheMouse()
    /// The Command History card (⇧⌘H) over the project's remembered terminal commands (FR-TERM-21).
    let commandHistory: CommandHistoryViewModel
    /// The Run segment: the project's tasks and the problems of the latest run (step 47).
    let run: RunPanelViewModel
    /// The terminal's image viewer beside the terminal (G11).
    let imageViewer: TerminalImageViewerViewModel
    /// The same viewer for editor-area terminals (Tabs mode), shown as an editor tab (IMGLINK).
    let tabImageViewer: TerminalImageViewerViewModel
    /// Each terminal tab's Chat (CHATVIEW); `nil` without Chat services (most tests).
    let chat: TerminalChatViewModel?
    /// The URL selected in the file tree or the Changes list (also moved to an activated editor tab's file).
    private(set) var selection: URL?

    @ObservationIgnored let environmentLoader: ShellEnvironmentLoader
    @ObservationIgnored let services: WorkspaceServices
    @ObservationIgnored private(set) var gitServices: GitServices?
    /// The repository root the git panel last reported (`nil`: not a repository, or not known yet).
    @ObservationIgnored private(set) var repositoryRoot: URL?
    /// A run of the workspace's background work is in progress (`WorkspaceViewModel+Start`).
    @ObservationIgnored var isRunning = false
    /// The run owned by the project window for the workspace's lifetime (`startForLifetime()`); cancelled by `close()`.
    @ObservationIgnored var lifetimeTask: Task<Void, Never>?
    /// The events of a watcher started again by the banner's Retry (`retryWatching()`); cancelled by `close()`.
    @ObservationIgnored var retriedWatchTask: Task<Void, Never>?
    /// The open started by the latest `select(_:)`: a double click waits for it, so the file opened by its first
    /// click is pinned instead of loaded a second time.
    @ObservationIgnored var lastSelectTask: Task<Void, Never>?
    /// Brings this workspace's window forward (deminiaturized, key and in front), set by the window's view
    /// (`ProjectWindowObserver`); `nil` without a window. Keeps AppKit out of the view model.
    @ObservationIgnored var windowActivator: (@MainActor () -> Void)?
    /// Whether this workspace's window is the window with this identity (`ObjectIdentifier` of its `NSWindow`), set by
    /// the window's view; `nil` without a window. Double-⇧ finds the key window's workspace with it.
    @ObservationIgnored var hostsWindow: (@MainActor (ObjectIdentifier) -> Bool)?
    /// Closes the project switcher if it is shown in this workspace's window, set by the window's view; `nil` without
    /// one. The window's other cards call it as they open, so cards close each other.
    @ObservationIgnored var dismissProjectSwitcher: (@MainActor () -> Void)?
    /// Whether the project switcher is shown in this window, set with `dismissProjectSwitcher` (`hasOpenCard`).
    @ObservationIgnored var isProjectSwitcherPresented: (@MainActor () -> Bool)?

    init(
        project: Project,
        layout: WorkspaceLayoutViewModel,
        environmentLoader: ShellEnvironmentLoader,
        services: WorkspaceServices,
        terminal: TerminalTabsViewModel,
        searchEverywhere context: SearchEverywhereContext,
        settingsErrors: SettingsErrorCenter = SettingsErrorCenter(),
        branchClock: BranchPopupClock = .system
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
        branchPopup = BranchPopupViewModel(
            projectRoot: project.url, git: git, logger: services.logger,
            now: branchClock.now, calendar: branchClock.calendar
        )
        commit = CommitViewModel(
            git: git, pasteboard: services.fileActions.pasteboard, announcer: services.announcer,
            logger: services.logger, drafts: services.settings
        )
        sessionChanges = SessionChangesViewModel(
            terminal: terminal, git: git, errors: errors, logger: services.logger
        )
        baseChanges = BaseChangesViewModel(
            projectRoot: project.url, git: git, errors: errors, logger: services.logger
        )
        (fileIndex, quickOpen, findInFiles) = Self.makeSearch(project: project, services: services, errors: errors)
        findPopup = Self.makeFindPopup(find: findInFiles, project: project, services: services)
        searchEverywhere = SearchEverywhereViewModel(files: quickOpen, context: context)
        detail = FileDetailViewModel(provider: services.fileInfo, errors: errors, logger: services.logger)
        unsavedChanges = UnsavedChangesPrompter()
        editorTabs = EditorTabsViewModel(
            project: project.url, service: services.textFiles, previews: services.previews, settings: services.settings,
            appearance: terminal.appearance, detail: detail, prompter: unsavedChanges, errors: errors,
            logger: services.logger
        )
        icons = FileIconStore(provider: services.fileIcons)
        toolWindows = ToolWindowsViewModel(store: services.settings, projectURL: project.url)
        commandHistory = Self.makeCommandHistory(project: project, services: services, terminal: terminal)
        run = Self.makeRun(project: project, services: services, terminal: terminal)
        imageViewer = Self.makeImageViewer(services: services)
        tabImageViewer = Self.makeImageViewer(services: services)
        chat = services.chat.map { TerminalChatViewModel(terminal: terminal, services: $0) }
        actions = FileTreeActionsViewModel(
            projectRoot: project.url, tree: tree, terminal: terminal,
            services: services.fileActions, errors: errors, logger: services.logger
        )
        connectSelection()
        connectCommit()
        connectEditorTabs()
        connectSearch()
        connectEditorActions()
        connectToolWindows()
        connectFocusMemory()
        connectCommandHistory()
        connectRun()
        connectSessionChanges()
        connectImageViewer()
        connectChat()
        connectTerminalTabs()
    }

    var projectName: String {
        project.name
    }

    /// Selects `url` (tree, Changes) and shows it in the main area like a single click (`openFromSelection`: a
    /// permanent or the preview tab; an open file is only activated), or a folder's Get Info; `nil` keeps the tabs.
    /// The editor choke point: the editor area is brought on screen first (`ContainerReveal`): a maximized terminal
    /// restores the layout; a maximized editor area stays, the file opening in it (CROSSMODE F12). Returns the task
    /// (awaited by tests).
    @discardableResult
    func select(_ url: URL?) -> Task<Void, Never> {
        if url != nil {
            reveal(.editorArea)
        }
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

    /// The workspace is going away (its window or Close Project, the app quits): stops its background work (the file
    /// event stream ends), saves pane sizes, ends every session.
    func close() {
        lifetimeTask?.cancel() // Kept (not `nil`): a later `start()` of a closed workspace returns at once.
        retriedWatchTask?.cancel()
        saveLayout()
        chat?.closeAll()
        terminal.terminateAll()
        terminal.commandRecorder?.flush()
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
        changes.onOpenDiff = { [weak self] row, root, pinned in
            self?.openDiff(of: row, repository: root, pinned: pinned)
        }
        editorTabs.onActivateDiff = { [weak self] key in
            self?.changes.follow(diff: key)
        }
        editorTabs.onDiffChip = { [weak self] action, path in
            self?.changes.perform(action, on: path)
        }
        editorTabs.onDiffHunk = { [weak self] action, selection, fileName in
            self?.changes.performHunk(action, selection, fileName: fileName)
        }
        git.onDiffStateChange = { [weak self] state in
            self?.editorTabs.gitStateChanged(state)
            self?.sessionChanges.requestRefresh() // The panel's refresh triggers refresh "This session" too,
            self?.baseChanges.requestRefresh() // and "Against <base>".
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
        editorTabs.resolveDiffService = { [weak self] in
            await self?.resolveGitServices()?.diff
        }
    }

    /// Connects the version control panels to the git services once; a later call (a restarted run) refreshes.
    ///
    /// Keyed on the panel being attached, not on the services being resolved: the Quick Open index, a restored diff
    /// tab or an AI tab's session baseline may resolve them first, and the panel must still be attached then
    /// (GITSTATUSHANG: it stayed on "Reading git status…" for good, since a refresh does nothing before `attach`).
    func connectGit() async {
        guard !git.isAttached else {
            git.requestRefresh() // Restarted: pick up changes made while the window was closed.
            return
        }
        let resolvedBefore = gitServices != nil
        guard let gitServices = await resolveGitServices() else {
            services.logger.log(level: GitPanelTrace.level, "Git panel: no shell environment, not attached")
            return
        }
        guard !git.isAttached else { return } // Another run attached it meanwhile.
        services.logger.log(level: GitPanelTrace.level, """
            Git panel: connecting (services resolved by another caller first: \(resolvedBefore, privacy: .public))
            """)
        git.attach(gitServices.status)
        branchPopup.attach(gitServices.branches, trust: gitServices.trust)
        changes.attach(gitServices)
        editorTabs.diffService = gitServices.diff
        commit.attach(gitServices.commit, trust: gitServices.trust.map { ($0, project.url) })
        sessionChanges.attach(gitServices.snapshot)
        baseChanges.attach(snapshot: gitServices.snapshot, worktrees: gitServices.worktrees)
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
