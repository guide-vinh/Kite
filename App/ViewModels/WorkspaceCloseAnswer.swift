import Foundation

/// Tells one waiting caller how the workspace's close questions ended (G5's Remove Worktree… waits for it): `true`
/// when the project closes (nothing to ask, or the user confirmed), `false` when the user cancelled. Before that it
/// tells the caller that the close guard started (`started`), so the caller can bound the wait for a window that
/// never answers without timing the user's own answers. `WorkspaceViewModel.shouldCloseWindow` reports here; nobody
/// waits for ordinary closes.
@MainActor
final class WorkspaceCloseAnswer {
    private var waiter: (@MainActor (Bool) -> Void)?
    private var starter: (@MainActor () -> Void)?

    /// The next answer goes to `waiter`, the guard's start to `started`. An earlier waiter is told `false` first (it
    /// never waits forever).
    func onNextAnswer(started: (@MainActor () -> Void)? = nil, _ waiter: @escaping @MainActor (Bool) -> Void) {
        report(false)
        starter = started
        self.waiter = waiter
    }

    /// The close guard runs (its questions, if any, are being asked).
    func guardStarted() {
        let starter = starter
        self.starter = nil
        starter?()
    }

    func report(_ closes: Bool) {
        let waiter = waiter
        self.waiter = nil
        starter = nil
        waiter?(closes)
    }

    /// The caller stopped waiting (its bound passed): a later answer goes nowhere.
    func withdraw() {
        waiter = nil
        starter = nil
    }
}
