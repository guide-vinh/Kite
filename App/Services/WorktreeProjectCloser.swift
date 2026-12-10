import Foundation

/// Closes an open project before Remove Worktree… deletes its folder (G5), through the window's own close path (the
/// rail's Close Project…): its close guard asks about running processes and unsaved changes, and a Cancel there stops
/// the removal. Answers once the questions ended (`WorkspaceCloseAnswer`). The wait for the guard to start is bounded
/// (`startLimit`): a window record without an AppKit window, or a window that refuses to close (an open sheet), never
/// answers, and the removal stops with `.notClosed` instead of waiting forever.
@MainActor
struct WorktreeProjectCloser {
    /// How closing ended.
    enum Outcome: Equatable {
        /// Closed, or it was not open.
        case closed
        /// The user cancelled a close question.
        case cancelled
        /// The window's close guard did not start within `startLimit`; the project stays open.
        case notClosed
    }

    /// The open workspace's answer slot for `url`; `nil` when the project is not open.
    var answer: @MainActor (URL) -> WorkspaceCloseAnswer?
    /// Whether a project window holds `url` (the window's close guard can then be asked).
    var hasWindow: @MainActor (URL) -> Bool
    /// Asks the project's window to close it (`ProjectWindowCoordinator.requestClose`).
    var requestClose: @MainActor (URL) -> Void
    /// Closes the workspace directly (a workspace without a window: nothing to ask in).
    var closeWorkspace: @MainActor (URL) -> Void
    var startLimit: Duration = Timing.worktreeCloseGuardStartLimit

    func close(_ url: URL) async -> Outcome {
        guard let answer = answer(url) else {
            return .closed
        }
        guard hasWindow(url) else {
            closeWorkspace(url)
            return .closed
        }
        return await withCheckedContinuation { continuation in
            let reply = OnceReply(continuation)
            let limit = startLimit
            let bound = Task { @MainActor in
                do {
                    try await Task.sleep(for: limit)
                } catch {
                    return // Cancelled: the guard started in time.
                }
                answer.withdraw()
                reply.send(.notClosed)
            }
            answer.onNextAnswer(started: { bound.cancel() }) { closes in
                bound.cancel()
                reply.send(closes ? .closed : .cancelled)
            }
            requestClose(url)
        }
    }

    /// Resumes the continuation once; later replies (the bound after the answer, or the reverse) are dropped.
    @MainActor
    private final class OnceReply {
        private var continuation: CheckedContinuation<Outcome, Never>?

        init(_ continuation: CheckedContinuation<Outcome, Never>) {
            self.continuation = continuation
        }

        func send(_ outcome: Outcome) {
            continuation?.resume(returning: outcome)
            continuation = nil
        }
    }
}
