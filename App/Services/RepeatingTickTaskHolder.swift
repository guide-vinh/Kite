import os

/// The tick's running task behind a lock, so `RepeatingTick`'s nonisolated `deinit` can cancel it.
final class RepeatingTickTaskHolder: Sendable {
    private let task = OSAllocatedUnfairLock<Task<Void, Never>?>(initialState: nil)

    var isSet: Bool {
        task.withLock { $0 != nil }
    }

    /// Cancels the task held now and holds `next` instead.
    func replace(with next: Task<Void, Never>?) {
        let previous = task.withLock { current in
            let previous = current
            current = next
            return previous
        }
        previous?.cancel()
    }
}
