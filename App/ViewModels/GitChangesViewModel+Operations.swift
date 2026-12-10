import CoreKit
import Foundation

/// Runs the Changes panel's operations: one at a time, in order, so a burst of Space presses cannot race. Each reads
/// the status first and acts on what it says now (`GitChangesPlan`); the list refreshes after each (`requestRefresh`
/// is coalesced), whether it worked or not. All git and file work is `async`, off the main thread.
///
/// The exception is one plain row's stage or unstage (`GitOptimisticMove`, UX1-09): its row moves at once, before
/// git runs, and it plans against the status on screen; a failure moves the row back.
extension GitChangesViewModel {
    /// Queues `operation`.
    func enqueue(_ operation: GitChangesOperation) {
        pending.append(operation)
        guard worker == nil else { return }
        worker = Task { [weak self] in
            await self?.drain()
        }
    }

    /// Waits until every queued operation has run and the list has refreshed (tests).
    func waitUntilIdle() async {
        await markResolvedCheck?.value
        while let worker {
            await worker.value
        }
        await git.waitUntilIdle()
    }

    private func drain() async {
        while !pending.isEmpty {
            let operation = pending.removeFirst()
            await run(operation)
            git.requestRefresh()
        }
        worker = nil
    }

    private func run(_ requested: GitChangesOperation) async {
        guard let services else { return }
        // The question about unsaved edits comes first: the status must be the last thing read before the move.
        let operation = await afterAskingAboutUnsavedFiles(requested)
        guard let index = await trustedIndex(for: operation, services: services) else { return }
        if let shown = git.shownStatus, let moved = GitOptimisticMove.status(after: operation, in: shown) {
            await runOptimistically(operation, shown: shown, moved: moved, services: services, index: index)
            return
        }
        do throws(GitError) {
            let status = try await services.status.status(at: projectRoot)
            let plan = GitChangesPlan(operation, status: status)
            if plan.skippedTrash > 0 {
                logger.info("Skipped files that are no longer untracked")
                errors.report(GitChangesFailure.trashSkipped(files: plan.skippedTrash))
            }
            for step in plan.steps {
                guard await execute(step, index: index, root: status.root) else { return }
            }
        } catch {
            report(error, during: operation.failureStep)
        }
    }

    /// One plain row (UX1-09): the row moves at once and git runs against the status on screen, with no status read
    /// first. A failure puts the row back, and the selection too unless the user selected another row meanwhile
    /// (review B-M2, C-m2), then reports the error unless a fresh read shows the row changed meanwhile; either way the
    /// refresh that follows reconciles. A click on the moved row opens its diff only once git has run (C-m3).
    private func runOptimistically(
        _ operation: GitChangesOperation,
        shown: GitRepositoryStatus,
        moved: GitRepositoryStatus,
        services: GitServices,
        index: any GitIndexManaging
    ) async {
        let selectedBefore = selectionMemo
        git.showOptimisticStatus(moved)
        beginOptimisticHold(of: operation)
        var failure: (error: GitError, step: BranchGitStep)?
        for step in GitChangesPlan(operation, status: shown).steps where failure == nil {
            _ = await execute(step, index: index, root: shown.root) { failure = ($0, $1) }
        }
        let held = endOptimisticHold() // Before the rollback, whose status may move the selection.
        git.endOptimisticStatus(restoring: failure == nil ? nil : shown)
        if failure != nil {
            held.isSelectionUntouched ? restoreSelection(selectedBefore) : forgetChipMove()
        }
        openDeferredDiff(of: held.hold)
        guard let failure else { return }
        await reportUnlessChanged(failure.error, during: failure.step, of: operation, status: services.status)
    }

    /// GITTRUST: the index service the operation runs with, after the trust step (`RepositoryTrustGate`): the
    /// standard one, or its copy that runs no repository hook. `nil` when the user cancelled (nothing runs, nothing is
    /// reported) or the inspection failed (reported). Asked before the row moves, so a Cancel leaves the list as it is.
    private func trustedIndex(
        for operation: GitChangesOperation, services: GitServices
    ) async -> (any GitIndexManaging)? {
        guard let trust = services.trust, let action = operation.trustAction else { return services.index }
        do throws(GitError) {
            return try await trust.authorize(action, in: projectRoot, origin: projectRoot).service(services.index)
        } catch {
            report(error, during: operation.failureStep)
            return nil
        }
    }

    /// The optimistic plan used the list on screen, not a status read just before (review B-m1). One read now: when
    /// it has nothing left for the operation to do (the file was deleted or staged meanwhile, say by a command in
    /// the terminal), nothing is reported, as the status-first path skips such a file. A failed read reports the error.
    private func reportUnlessChanged(
        _ error: GitError, during step: BranchGitStep, of operation: GitChangesOperation, status: any GitService
    ) async {
        do throws(GitError) {
            let fresh = try await status.status(at: projectRoot)
            if GitChangesPlan(operation, status: fresh).steps.isEmpty {
                logger.info("Skipped a file whose state changed before git ran")
                forgetChipMove()
                return
            }
        } catch {
            logger.error("The status read after a failed operation failed too")
        }
        report(error, during: step)
    }

    /// `true` when the next step may run. A failure goes to `onFailure`, or by default to the error banner.
    private func execute(
        _ step: GitChangesPlan.Step,
        index: any GitIndexManaging,
        root: URL,
        onFailure: ((GitError, BranchGitStep) -> Void)? = nil
    ) async -> Bool {
        let failed = onFailure ?? { [weak self] error, step in self?.report(error, during: step) }
        switch step {
        case let .stage(paths):
            return await attempt(.staging, failed) { () throws(GitError) in try await index.stage(paths, in: root) }
        case let .unstage(paths):
            return await attempt(.unstaging, failed) { () throws(GitError) in try await index.unstage(paths, in: root) }
        case .stageAll:
            return await attempt(.staging, failed) { () throws(GitError) in try await index.stageAll(in: root) }
        case .unstageAll:
            return await attempt(.unstaging, failed) { () throws(GitError) in try await index.unstageAll(in: root) }
        case let .discard(paths):
            return await attempt(.discarding, failed) { () throws(GitError) in
                try await index.discardWorktreeChangesDestructively(paths, in: root)
            }
        case let .trash(paths):
            return await moveToTrash(paths, root: root)
        }
    }

    private func attempt(
        _ step: BranchGitStep,
        _ failed: (GitError, BranchGitStep) -> Void,
        _ work: () async throws(GitError) -> Void
    ) async -> Bool {
        do throws(GitError) {
            try await work()
            return true
        } catch {
            failed(error, step)
            return false
        }
    }

    private func report(_ error: GitError, during step: BranchGitStep) {
        forgetChipMove()
        logger.error("A Changes panel operation failed") // Never the error's text: it can hold paths.
        errors.report(GitStepFailure(error: error, step: step))
    }

    /// Stops at the first failure; the list shows what is left.
    private func moveToTrash(_ paths: [GitRepositoryPath], root: URL) async -> Bool {
        for path in paths {
            guard let url = Self.url(of: path, in: root) else {
                report(.unsupportedPath, during: .discarding)
                return false
            }
            do throws(FileSystemError) {
                try await files.moveToTrash(url, root: root)
            } catch {
                logger.error("Moving an untracked file to the Trash failed")
                errors.report(error)
                return false
            }
            await onItemTrashed?(url)
        }
        return true
    }

    /// Drops the untracked files the user chose to keep in the unsaved-changes question.
    private func afterAskingAboutUnsavedFiles(_ operation: GitChangesOperation) async -> GitChangesOperation {
        guard case let .discard(tracked, untracked) = operation, let root = presentation?.repositoryRoot else {
            return operation
        }
        var confirmed: [GitRepositoryPath] = []
        for path in untracked {
            if let url = Self.url(of: path, in: root), await confirmTrashingItem?(url) == false {
                continue
            }
            confirmed.append(path)
        }
        return .discard(tracked: tracked, untracked: confirmed)
    }

    /// `nil` for a path that is not valid UTF-8: no URL could be trusted to name that file.
    static func url(of path: GitRepositoryPath, in root: URL) -> URL? {
        path.utf8String.map { root.appending(path: $0, directoryHint: .notDirectory) }
    }
}

private extension GitChangesOperation {
    /// What the trust step names; `nil` for a discard of untracked files alone (they go to the Trash; no git runs).
    var trustAction: RepositoryTrustAction? {
        switch self {
        case .stage, .stageAll, .markResolved: .stage
        case .unstage, .unstageAll: .unstage
        case let .discard(tracked, _): tracked.isEmpty ? nil : .discard
        }
    }

    /// What a failed status read stopped.
    var failureStep: BranchGitStep {
        switch self {
        case .stage, .stageAll, .markResolved: .staging
        case .unstage, .unstageAll: .unstaging
        case .discard: .discarding
        }
    }
}
