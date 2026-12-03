import CoreKit
import Foundation
import Observation
import os

/// Terminal → New AI Session in New Worktree… (G5, modelled on `CoordinatorLauncher`): reads the project's worktree
/// context, shows the name sheet (`prompt`), and once git made the worktree opens it as a project where the router
/// puts it and starts an AI tab there with the last-used agent (`TerminalTabsViewModel.startAISession`, so G2's
/// baseline and G3's board work unchanged): at once when its workspace exists, else when the registry makes it
/// (`workspaceCreated(_:)`; only the latest request waits). Errors before the sheet and after git go to the calling
/// window's banner; git's errors stay in the sheet. `.worktreeBaseNotRecorded` opens the worktree as usual and shows
/// that notice in the new project's banner.
@MainActor
@Observable
final class WorktreeSessionLauncher {
    struct Dependencies {
        /// The worktree service, built once the login-shell environment is ready; `nil` when it cannot be.
        var service: @MainActor () async -> (any GitWorktreeManaging)?
        var opener: any ProjectFolderOpening
        /// Shows the project from outside a view (no presenter): `ProjectWindowRouter.placeFromSystem`.
        var placeFromSystem: @MainActor (URL) -> Void
        /// Starts the AI tab in the open workspace of the project; `false` while it has no workspace.
        var startSession: @MainActor (URL) -> Bool
        /// Shows the notice in the project's workspace banner (called right after `startSession` succeeded).
        var showNotice: @MainActor (URL, GitError) -> Void
        /// A worktree was added to the repository of these projects: their facts are read again.
        var worktreesChanged: @MainActor ([URL]) -> Void
        var logger: Logger
        /// The trust step before the worktree is added (GITTRUST), asked before the name sheet; `nil` (tests): none.
        var trust: @MainActor () async -> RepositoryTrustGate? = { nil }
    }

    /// The name sheet, shown in the window of `prompt.project`; `nil` when none is open.
    private(set) var prompt: WorktreeNamePromptViewModel?
    /// Set while the context is read, so a second trigger meanwhile does nothing.
    private(set) var isPreparing = false

    @ObservationIgnored private let dependencies: Dependencies
    /// Where the sheet's worktree opens (the calling view's presenter; `nil` from outside a view) and its errors go.
    @ObservationIgnored private var presenter: (any ProjectPresenting)?
    @ObservationIgnored private var errors: WorkspaceErrorReporter?
    /// The project of the latest request, while its workspace did not exist yet (at most one).
    @ObservationIgnored private var pendingProject: URL?
    @ObservationIgnored private var pendingNotice: GitError?

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    /// The menu item: reads the context of `project` and shows the sheet in its window. Does nothing while a sheet is
    /// open or the context is being read. A failure goes to `errors` (the calling window's banner).
    func begin(from project: URL, presenter: (any ProjectPresenting)?, errors: WorkspaceErrorReporter?) async {
        guard prompt == nil, !isPreparing else {
            return
        }
        isPreparing = true
        defer { isPreparing = false }
        guard let service = await dependencies.service() else {
            errors?.report(GitError.gitNotFound)
            return
        }
        let context: GitWorktreeContext
        do throws(GitError) {
            context = try await service.context(for: project)
        } catch {
            dependencies.logger.error("Worktree context could not be read")
            errors?.report(error)
            return
        }
        guard !context.isSubmodule else {
            errors?.report(GitError.worktreeInSubmodule)
            return
        }
        guard let chosen = await trusted(service, project: project, errors: errors) else {
            return // Cancelled in the trust step, or its check failed (shown): no sheet, nothing runs.
        }
        self.presenter = presenter
        self.errors = errors
        prompt = makePrompt(project: project, context: context, service: chosen)
    }

    /// The service the add runs with after the trust step; `nil` when cancelled or the check failed (reported).
    private func trusted(
        _ service: any GitWorktreeManaging, project: URL, errors: WorkspaceErrorReporter?
    ) async -> (any GitWorktreeManaging)? {
        guard let trust = await dependencies.trust() else { return service }
        do throws(GitError) {
            return try await trust.authorize(.addWorktree, in: project, origin: project).service(service)
        } catch {
            dependencies.logger.error("Repository code check failed before adding a worktree")
            errors?.report(error)
            return nil
        }
    }

    /// Esc and Cancel: closes the sheet; nothing is made. Ignored while git works.
    func cancel() {
        guard prompt?.isCreating != true else {
            return
        }
        prompt = nil
    }

    /// The registry made the workspace of `url`: a pending AI tab starts there.
    func workspaceCreated(_ url: URL) {
        guard pendingProject == url else {
            return
        }
        start(url)
    }

    private func makePrompt(
        project: URL, context: GitWorktreeContext, service: any GitWorktreeManaging
    ) -> WorktreeNamePromptViewModel {
        WorktreeNamePromptViewModel(
            project: project,
            context: context,
            issues: { service.branchNameIssues($0, in: $1) },
            add: { branch throws(GitError) in try await service.addWorktree(branch: branch, in: project) },
            finish: { [weak self] created in
                Task { await self?.created(created, from: project) }
            }
        )
    }

    /// The worktree exists: the sheet goes, the project opens, its AI tab starts.
    private func created(_ created: WorktreeNamePromptViewModel.Created, from origin: URL) async {
        prompt = nil
        pendingProject = nil // Only the latest request waits.
        pendingNotice = created.baseNotRecorded ? .worktreeBaseNotRecorded : nil
        dependencies.worktreesChanged([origin])
        guard let project = await dependencies.opener.open(created.folder, reportingTo: errors) else {
            pendingNotice = nil
            return // The error is shown.
        }
        if let presenter {
            presenter.present(project)
        } else {
            dependencies.placeFromSystem(project.url)
        }
        start(project.url)
        dependencies.worktreesChanged([project.url])
    }

    private func start(_ project: URL) {
        guard dependencies.startSession(project) else {
            pendingProject = project
            return
        }
        pendingProject = nil
        if let notice = pendingNotice {
            pendingNotice = nil
            dependencies.showNotice(project, notice)
        }
    }
}
