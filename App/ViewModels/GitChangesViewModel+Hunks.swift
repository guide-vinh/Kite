import CoreKit
import Foundation

/// One hunk's Stage, Unstage and Discard from the diff tab (HUNKS). They run one at a time, after the Changes panel's
/// queued operations, then the list and the diff tabs refresh (`requestRefresh`), whether git worked or not. A failure,
/// a stale hunk included (`GitError.hunkStale`), shows in the error banner. Discard asks first: `confirmHunkDiscard()`,
/// the card's destructive button, is the only way to it.
extension GitChangesViewModel {
    func performHunk(_ action: GitHunkAction, _ selection: GitHunkSelection, fileName: String) {
        switch action {
        case .stage, .unstage: runHunk(action, selection)
        case .discard: requestHunkDiscard(GitHunkDiscardRequest(selection: selection, fileName: fileName))
        }
    }

    func requestHunkDiscard(_ request: GitHunkDiscardRequest) {
        guard services != nil, discard.phase == .idle, makeRoomForCard?() != false else { return }
        hunkDiscard = request
    }

    /// The hunk card's destructive button.
    func confirmHunkDiscard() {
        guard let request = hunkDiscard else { return }
        hunkDiscard = nil
        restoreFocus?()
        runHunk(.discard, request.selection)
    }

    private func runHunk(_ action: GitHunkAction, _ selection: GitHunkSelection) {
        guard let hunks = services?.hunks else {
            logger.error("Hunk actions need the git services")
            return
        }
        let previous = hunkWork
        hunkWork = Task { [weak self] in
            await previous?.value
            await self?.worker?.value
            guard let self else { return }
            do throws(GitError) {
                switch action {
                case .stage: try await hunks.stageHunk(selection, in: projectRoot)
                case .unstage: try await hunks.unstageHunk(selection, in: projectRoot)
                case .discard: try await hunks.discardHunkDestructively(selection, in: projectRoot)
                }
            } catch {
                logger.error("A hunk action failed") // Never the error's text: it can hold paths.
                errors.report(GitStepFailure(error: error, step: action.failureStep))
            }
            git.requestRefresh()
        }
    }

    /// Waits for the hunk actions queued so far (tests).
    func waitForHunkWork() async {
        await hunkWork?.value
    }
}
