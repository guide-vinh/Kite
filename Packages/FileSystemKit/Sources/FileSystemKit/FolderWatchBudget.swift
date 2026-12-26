import os

/// How many folders may be watched at once, over all watches that share the budget: every one holds a file descriptor,
/// and the open projects together must leave enough of them for everything else the app does.
final class FolderWatchBudget: Sendable {
    let limit: Int
    private let used = OSAllocatedUnfairLock(initialState: 0)

    init(limit: Int) {
        self.limit = limit
    }

    /// Takes one place; `false` when none is left. `always`: takes it even then (a project's root folder).
    func take(always: Bool) -> Bool {
        used.withLock { used in
            guard always || used < limit else { return false }
            used += 1
            return true
        }
    }

    func giveBack() {
        used.withLock { $0 -= 1 }
    }
}
