import CoreKit
import Foundation

/// The switch flow's side effects (git spec §3): `BranchSwitchFlow` decides, this runs. The stash runs only from
/// `confirmStash()`, the answer of the confirmation card.
extension BranchPopupViewModel {
    /// The status's changed-file count, for the progress and stash cards.
    var changeCount: Int {
        git.changedFileCount
    }

    /// The refused card's rows, with their letters from the last status.
    func conflictRows(_ files: [String]) -> [BranchConflictRow] {
        if case let .ready(presentation) = git.state {
            return BranchConflictRow.rows(files: files, presentation: presentation)
        }
        return BranchConflictRow.rows(files: files, presentation: nil)
    }

    /// "Stash and switch…" on the refused card: asks. Nothing runs.
    func requestStash() {
        apply(.requestStash)
    }

    /// "Stash and switch" on the confirmation card, or ↩ on it.
    func confirmStash() {
        apply(.confirmStash)
    }

    /// Retry on an error card.
    func retry() {
        apply(.retry)
    }

    /// Feeds `event` to the flow and does what it asks.
    func apply(_ event: BranchSwitchEvent) {
        let command = flow.apply(event)
        switch command {
        case let .run(target):
            run(target.action == .create ? .createBranch : .switchBranch) { service, root throws(GitError) in
                switch target.action {
                case .existing: try await service.switchBranch(to: target.name, in: root)
                case .create: try await service.createBranch(named: target.name, switchToIt: true, in: root)
                }
            }
        case let .stashAndSwitch(target):
            run(.stashAndSwitch) { service, root throws(GitError) in
                _ = try await service.stashAndSwitch(to: target.name, in: root)
            }
        case .cancelRunning:
            stopRunning()
        case nil:
            break
        }
        if flow.phase == .closed {
            close()
        }
    }

    /// Runs `work` after the trust step (GITTRUST) for `action`; a Cancel there closes the popup and runs nothing.
    private func run(
        _ action: RepositoryTrustAction,
        _ work: @escaping @Sendable (any GitBranchManaging, URL) async throws(GitError) -> Void
    ) {
        guard let service else { return }
        let trust = trust
        operationID += 1
        let id = operationID
        startProgressTimer(for: id)
        let root = projectRoot
        operationTask = Task { [weak self] in
            do throws(GitError) {
                let decision = try await trust?.authorize(action, in: root, origin: root) ?? .withRepositoryHooks
                guard let chosen = decision.service(service) else {
                    self?.trustCancelled(operation: id)
                    return
                }
                try await work(chosen, root)
                self?.finish(.succeeded, operation: id)
            } catch {
                self?.finish(.failed(error), operation: id)
            }
        }
    }

    private func startProgressTimer(for id: Int) {
        progressTask?.cancel()
        progressTask = Task { [weak self, progressDelay] in
            do {
                try await Task.sleep(for: progressDelay)
            } catch {
                return // Cancelled: git finished first.
            }
            guard let self, operationID == id else { return }
            apply(.progressDelayElapsed)
        }
    }

    /// Cancel: `ProcessKit` stops git; the popup is already closing. The status is read again when git is gone.
    private func stopRunning() {
        progressTask?.cancel()
        operationTask?.cancel()
    }

    private func finish(_ event: BranchSwitchEvent, operation id: Int) {
        // After every outcome: a failing post-checkout hook, or a Cancel that came late, may still have moved HEAD.
        git.requestRefresh()
        guard id == operationID, flow.phase.isRunning else { return }
        progressTask?.cancel()
        if case .failed = event {
            logger.error("Switching branches failed") // Never the error: `.switchFailed` carries git's output.
        }
        apply(event)
    }

    /// Cancel in the trust step: nothing ran; the popup closes as after Cancel while git runs.
    private func trustCancelled(operation id: Int) {
        guard id == operationID, flow.phase.isRunning else { return }
        progressTask?.cancel()
        apply(.cancel)
    }

    /// Waits until the running git command has ended (tests).
    func waitUntilOperationEnds() async {
        await operationTask?.value
    }
}
