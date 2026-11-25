import Foundation

/// The app's worktree actions (G5), one instance from the composition root: the facts of the open projects, New AI
/// Session in New Worktree… and Remove Worktree…. The menus and the rail ask it whether an item is enabled and why not.
@MainActor
final class WorktreeActions {
    let facts: ProjectWorktreeFacts
    let launcher: WorktreeSessionLauncher
    let removal: WorktreeRemovalViewModel
    /// The banner of the open project `url` (where a failed check started from there is shown).
    private let errors: @MainActor (URL) -> WorkspaceErrorReporter?

    init(
        facts: ProjectWorktreeFacts,
        launcher: WorktreeSessionLauncher,
        removal: WorktreeRemovalViewModel,
        errors: @escaping @MainActor (URL) -> WorkspaceErrorReporter?
    ) {
        self.facts = facts
        self.launcher = launcher
        self.removal = removal
        self.errors = errors
    }

    /// Why New AI Session in New Worktree… is disabled for `workspace`; `nil` when it is enabled.
    func newSessionUnavailableReason(_ workspace: WorkspaceViewModel?) -> WorktreeUnavailableReason? {
        guard let workspace else {
            return .noProject
        }
        if launcher.isPreparing || launcher.prompt != nil {
            return .busy
        }
        switch facts.fact(for: workspace.project.url) {
        case nil:
            return .reading
        case let fact? where fact.kind == .notRepository:
            return .notRepository
        case let fact? where fact.isSubmodule:
            return .submodule
        case let fact?:
            if case let .failed(message) = fact.kind {
                return .failed(message: message)
            }
        }
        return workspace.terminal.canStartAISession ? nil : .cannotOpenTab
    }

    /// Why Remove Worktree… is disabled for the project `url`; `nil` when it is a linked worktree.
    func removalUnavailableReason(_ url: URL?) -> WorktreeUnavailableReason? {
        guard let url else {
            return .noProject
        }
        if removal.isWorking || removal.prompt != nil {
            return .busy
        }
        switch facts.fact(for: url)?.kind {
        case nil:
            return .reading
        case .notRepository:
            return .notWorktree
        case .main:
            return .mainWorktree
        case .linked:
            return nil
        case let .failed(message):
            return .failed(message: message)
        }
    }

    /// The menu item in `workspace`'s window.
    func newSession(in workspace: WorkspaceViewModel, presenter: (any ProjectPresenting)?) async {
        await launcher.begin(from: workspace.project.url, presenter: presenter, errors: workspace.errors)
    }

    /// Remove Worktree… for the project `url`, its dialogs shown in the window of `origin` (the Git menu: the project
    /// itself; the rail: the window's active project).
    func remove(_ url: URL, origin: URL) async {
        guard let fact = facts.fact(for: url), fact.isLinked else {
            return
        }
        await removal.begin(
            fact.worktreeFolder ?? url, mainWorktree: fact.mainWorktree, origin: origin, errors: errors(origin)
        )
    }
}
