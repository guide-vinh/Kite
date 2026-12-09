import CoreKit
import Foundation

/// The merge message (git spec G07): filled in once per merge, into an empty field. Text the user typed is never
/// replaced, and a field the user cleared stays clear for the rest of that merge.
extension CommitViewModel {
    func reconcileMerge(with presentation: GitStatusPresentation) {
        guard presentation.operation == .merging else {
            endMerge()
            return
        }
        guard !hasSeenMerge else { return }
        hasSeenMerge = true
        guard draft.isEmpty, let service else { return }
        let root = presentation.repositoryRoot
        mergeTask = Task { [weak self] in
            do throws(GitError) {
                let message = try await service.pendingMergeMessage(in: root)
                self?.prefill(message)
            } catch {
                self?.log(.mergeMessageFailed)
                self?.failure = CommitFailure(title: .error(error))
            }
        }
    }

    private func prefill(_ message: String?) {
        guard hasSeenMerge, draft.isEmpty, let message, !message.isEmpty else { return }
        prefilledMessage = message // First: the draft's write sees a merge message, not a draft (`+Draft`).
        draft = message
    }

    /// A merge that ended without a commit from here (aborted, or concluded in the terminal) leaves no text of its own
    /// behind: an unedited merge message would describe a merge that is gone.
    private func endMerge() {
        guard hasSeenMerge else { return }
        hasSeenMerge = false
        if draft == prefilledMessage {
            draft = ""
        }
        prefilledMessage = nil
    }
}
