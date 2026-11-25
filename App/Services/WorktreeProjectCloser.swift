import Foundation

/// Closes an open project before Remove Worktree… deletes its folder (G5), through the window's own close path (the
/// rail's Close Project…): its close guard asks about running processes and unsaved changes, and a Cancel there stops
/// the removal. Answers once the questions ended (`WorkspaceCloseAnswer`).
@MainActor
struct WorktreeProjectCloser {
    /// The open workspace's answer slot for `url`; `nil` when the project is not open.
    var answer: @MainActor (URL) -> WorkspaceCloseAnswer?
    /// Whether a project window holds `url` (the window's close guard can then be asked).
    var hasWindow: @MainActor (URL) -> Bool
    /// Asks the project's window to close it (`ProjectWindowCoordinator.requestClose`).
    var requestClose: @MainActor (URL) -> Void
    /// Closes the workspace directly (a workspace without a window: nothing to ask in).
    var closeWorkspace: @MainActor (URL) -> Void

    /// `true` once `url` is closed (or was not open); `false` when the user cancelled a close question.
    func close(_ url: URL) async -> Bool {
        guard let answer = answer(url) else {
            return true
        }
        guard hasWindow(url) else {
            closeWorkspace(url)
            return true
        }
        return await withCheckedContinuation { continuation in
            answer.onNextAnswer { continuation.resume(returning: $0) }
            requestClose(url)
        }
    }
}
