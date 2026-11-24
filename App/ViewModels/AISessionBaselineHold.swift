/// One baseline snapshot under way and the command waiting for it (FR-GIT-21). `wait(limit:)` returns when the
/// snapshot lands or the limit passes, whichever comes first; the command is then typed (`markReleased()`), and a
/// snapshot that lands after that is "taken after the start".
@MainActor
final class AISessionBaselineHold {
    /// The snapshot is taken for an agent already running (started by hand).
    let isAfterStart: Bool
    private(set) var hasLanded = false
    private(set) var isReleased = false
    /// The session ended before the snapshot landed (the tool was not found): the baseline is dropped.
    private(set) var isDropped = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(isAfterStart: Bool) {
        self.isAfterStart = isAfterStart
    }

    /// Whether the baseline that lands now is marked "taken after the start".
    var landsAfterStart: Bool {
        isAfterStart || isReleased
    }

    func landed() {
        hasLanded = true
        resumeWaiters()
    }

    func markReleased() {
        isReleased = true
    }

    func drop() {
        isDropped = true
        resumeWaiters()
    }

    /// Returns once the snapshot landed or `limit` passed.
    func wait(limit: Duration) async {
        guard !hasLanded, !isDropped else {
            return
        }
        let timeout = Task { [weak self] in
            // `try?`: a cancelled sleep only means the snapshot landed first; nothing else cancels it.
            try? await Task.sleep(for: limit)
            self?.resumeWaiters()
        }
        await withCheckedContinuation { waiters.append($0) }
        timeout.cancel()
    }

    private func resumeWaiters() {
        let waiting = waiters
        waiters = []
        waiting.forEach { $0.resume() }
    }
}
