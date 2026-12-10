import CoreKit
import Foundation
import Observation
import os

/// Remove Worktree… (G5, plan "Removal"), every step from the user's explicit action: the removal check, then one
/// dialog (`prompt`, shown in the window of `prompt.origin`): refused for the main or a locked worktree; a
/// confirmation when clean; a refusal naming the changed files and unmerged commits, whose "Remove Anyway…" leads to a
/// second dialog that names what is lost. Only that second dialog removes past changes or unmerged commits. Before git
/// runs the worktree's project is closed through its window's close guard (a Cancel there removes nothing). No branch
/// is ever deleted. Failures go to the main project's banner, else the Welcome banner.
@MainActor
@Observable
final class WorktreeRemovalViewModel {
    struct Dependencies {
        var service: @MainActor () async -> (any GitWorktreeManaging)?
        /// Closes the worktree's open projects: `.cancelled` when the user cancelled a close question, `.notClosed`
        /// when a window never answered (bounded wait).
        var closeProject: @MainActor (URL) async -> WorktreeProjectCloser.Outcome
        /// Shows `error` in the banner of the open project of `mainWorktree`, else the Welcome banner.
        var report: @MainActor (_ error: WorktreeRemovalError, _ mainWorktree: URL?) -> Void
        /// The removed folder leaves the recent projects.
        var forgetRecent: @MainActor (URL) -> Void
        /// The repository's worktrees changed: the facts of the removed folder and the main project are read again.
        var worktreesChanged: @MainActor (_ removed: URL, _ mainWorktree: URL?) -> Void
        var logger: Logger
        /// The trust step before a removal (GITTRUST), asked before the confirmation; `nil` (tests): none.
        var trust: @MainActor () async -> RepositoryTrustGate? = { nil }
    }

    /// The dialog shown now; `nil` when none.
    private(set) var prompt: WorktreeRemovalPrompt?
    /// Set from the check until git answered: a second trigger meanwhile does nothing.
    private(set) var isWorking = false

    @ObservationIgnored private let dependencies: Dependencies
    @ObservationIgnored private var mainWorktree: URL?
    /// The service the confirmed removal runs with, chosen in the trust step.
    @ObservationIgnored private var removalService: (any GitWorktreeManaging)?
    /// The prompt the latest `cancel()` closed (an alert's dismissal may cancel just before its button's action).
    @ObservationIgnored private var lastCancelled: UUID?

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    /// The menu item or the rail's context menu: checks `worktree` and shows the first dialog in `origin`'s window.
    /// `errors`: where a failed check is shown (the calling window's banner).
    func begin(_ worktree: URL, mainWorktree: URL?, origin: URL, errors: WorkspaceErrorReporter?) async {
        guard !isWorking, prompt == nil else {
            return
        }
        isWorking = true
        defer { isWorking = false }
        self.mainWorktree = mainWorktree
        guard let service = await dependencies.service() else {
            report(.gitNotFound, to: errors)
            return
        }
        do throws(GitError) {
            let check = try await service.removalCheck(of: worktree)
            let step = WorktreeRemovalStep.first(for: check)
            removalService = service
            if step.canLeadToRemoval {
                let trust = await dependencies.trust()
                let decision = try await trust?.authorize(.removeWorktree, in: worktree, origin: origin)
                guard let chosen = (decision ?? .withRepositoryHooks).service(service) else {
                    return // Cancelled in the trust step: no dialog, nothing is removed.
                }
                removalService = chosen
            }
            lastCancelled = nil
            prompt = WorktreeRemovalPrompt(worktree: worktree, origin: origin, step: step)
        } catch {
            dependencies.logger.error("Worktree removal check failed")
            report(error, to: errors)
        }
    }

    /// Cancel, OK, Esc or a dismissal: nothing is removed.
    func cancel() {
        lastCancelled = prompt?.id
        prompt = nil
    }

    /// "Remove Anyway…" on the refusal `shown`: the second dialog, which names what is lost. `shown` is the prompt the
    /// alert presented, so the order of the alert's dismissal (which cancels) and this action does not matter.
    func removeAnyway(_ shown: WorktreeRemovalPrompt) {
        guard isCurrent(shown), case let .refused(check) = shown.step, check.canRemoveDiscardingChanges else {
            return
        }
        var next = shown
        next.step = .confirmLoss(check)
        prompt = next
    }

    /// The destructive button of the clean confirmation or of the second dialog `shown`.
    func confirm(_ shown: WorktreeRemovalPrompt) async {
        guard isCurrent(shown), !isWorking else {
            return
        }
        let consent: GitWorktreeRemovalConsent
        switch shown.step {
        case .confirm:
            consent = .clean
        case let .confirmLoss(check):
            // After the second dialog only: `.discardingChanges` when files change (the only `--force`), else
            // `.keepingUnmergedCommits` (the commits stay on the branch).
            guard let required = check.requiredConsent else { return }
            consent = required
        case .refusedMain, .refusedLocked, .refused:
            return // These dialogs have no destructive button.
        }
        prompt = nil
        await remove(shown.worktree, consent: consent)
    }

    /// `shown` is the prompt on screen, or the one the alert's dismissal just cancelled.
    private func isCurrent(_ shown: WorktreeRemovalPrompt) -> Bool {
        prompt == nil ? lastCancelled == shown.id : prompt?.id == shown.id
    }

    private func remove(_ worktree: URL, consent: GitWorktreeRemovalConsent) async {
        isWorking = true
        defer { isWorking = false }
        switch await dependencies.closeProject(worktree) {
        case .closed:
            break
        case .cancelled:
            return // The user kept the project open: nothing is removed.
        case .notClosed:
            dependencies.logger.error("Worktree project did not close; removal stopped")
            dependencies.report(.projectNotClosed(path: worktree.path(percentEncoded: false)), mainWorktree)
            return
        }
        guard let service = removalService else {
            dependencies.report(.git(.gitNotFound), mainWorktree)
            return
        }
        do throws(GitError) {
            try await service.removeWorktree(at: worktree, consent: consent)
            dependencies.forgetRecent(worktree)
        } catch {
            dependencies.logger.error("Worktree removal failed")
            dependencies.report(.git(error), mainWorktree)
        }
        dependencies.worktreesChanged(worktree, mainWorktree)
    }

    private func report(_ error: GitError, to errors: WorkspaceErrorReporter?) {
        if let errors {
            errors.report(error)
        } else {
            dependencies.report(.git(error), mainWorktree)
        }
    }
}
