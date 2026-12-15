import Foundation

/// The workspace's parts that `init` builds from the project and its services (the file tree, the version control
/// panels, the editor, the file actions), each built once.
extension WorkspaceViewModel {
    /// The project's file tree (built once, in `init`).
    static func makeTree(
        project: Project, services: WorkspaceServices, errors: WorkspaceErrorReporter
    ) -> FileTreeViewModel {
        FileTreeViewModel(
            root: project.url, lister: services.lister, store: services.settings,
            errors: errors, logger: services.logger
        )
    }

    /// The version control panels over `git`: the Changes list, the branch popup, the commit area, "This session"
    /// and "Against <base>" (built once, in `init`).
    static func makeGitPanels(
        git: GitPanelViewModel, project: Project, services: WorkspaceServices, terminal: TerminalTabsViewModel,
        errors: WorkspaceErrorReporter, branchClock: BranchPopupClock
    ) -> (GitChangesViewModel, BranchPopupViewModel, CommitViewModel, SessionChangesViewModel, BaseChangesViewModel) {
        let changes = GitChangesViewModel(
            git: git, projectRoot: project.url, files: services.fileActions.fileOperations, errors: errors,
            logger: services.logger
        )
        let branchPopup = BranchPopupViewModel(
            projectRoot: project.url, git: git, logger: services.logger,
            now: branchClock.now, calendar: branchClock.calendar
        )
        let commit = CommitViewModel(
            git: git, pasteboard: services.fileActions.pasteboard, announcer: services.announcer,
            logger: services.logger, drafts: services.settings
        )
        let sessionChanges = SessionChangesViewModel(
            terminal: terminal, git: git, errors: errors, logger: services.logger
        )
        let baseChanges = BaseChangesViewModel(
            projectRoot: project.url, git: git, errors: errors, logger: services.logger
        )
        return (changes, branchPopup, commit, sessionChanges, baseChanges)
    }

    /// The selection's details, the Save / Don't Save / Cancel question and the editor tabs that use both (built once,
    /// in `init`).
    static func makeEditor(
        project: Project, services: WorkspaceServices, terminal: TerminalTabsViewModel, errors: WorkspaceErrorReporter
    ) -> (FileDetailViewModel, UnsavedChangesPrompter, EditorTabsViewModel) {
        let detail = FileDetailViewModel(provider: services.fileInfo, errors: errors, logger: services.logger)
        let unsavedChanges = UnsavedChangesPrompter()
        let editorTabs = EditorTabsViewModel(
            project: project.url, service: services.textFiles, previews: services.previews, settings: services.settings,
            appearance: terminal.appearance, detail: detail, prompter: unsavedChanges, errors: errors,
            logger: services.logger
        )
        return (detail, unsavedChanges, editorTabs)
    }

    /// The context menu actions of the file tree and the Changes rows (built once, in `init`).
    static func makeActions(
        project: Project, tree: FileTreeViewModel, terminal: TerminalTabsViewModel, services: WorkspaceServices,
        errors: WorkspaceErrorReporter
    ) -> FileTreeActionsViewModel {
        FileTreeActionsViewModel(
            projectRoot: project.url, tree: tree, terminal: terminal,
            services: services.fileActions, quickLook: services.previews.quickLook, errors: errors,
            logger: services.logger
        )
    }
}
