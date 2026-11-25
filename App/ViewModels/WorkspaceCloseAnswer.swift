import Foundation

/// Tells one waiting caller how the workspace's close questions ended (G5's Remove Worktree… waits for it): `true`
/// when the project closes (nothing to ask, or the user confirmed), `false` when the user cancelled.
/// `WorkspaceViewModel.shouldCloseWindow` reports here; nobody waits for ordinary closes.
@MainActor
final class WorkspaceCloseAnswer {
    private var waiter: (@MainActor (Bool) -> Void)?

    /// The next answer goes to `waiter`. An earlier waiter is told `false` first (it never waits forever).
    func onNextAnswer(_ waiter: @escaping @MainActor (Bool) -> Void) {
        report(false)
        self.waiter = waiter
    }

    func report(_ closes: Bool) {
        let waiter = waiter
        self.waiter = nil
        waiter?(closes)
    }
}
