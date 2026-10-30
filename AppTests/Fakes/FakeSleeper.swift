import Foundation

/// A debounce clock for tests: `sleep(_:)` waits until `advance()` instead of real time, and throws
/// `CancellationError` when its task is cancelled (as `Task.sleep` does). Records every requested duration.
actor FakeSleeper {
    private(set) var durations: [Duration] = []
    private var waiting: [UUID: CheckedContinuation<Void, Never>] = [:]

    init() {}

    /// The number of sleeps waiting for `advance()`.
    var pendingCount: Int {
        waiting.count
    }

    func sleep(_ duration: Duration) async throws {
        durations.append(duration)
        let id = UUID()
        await withTaskCancellationHandler {
            await suspend(id)
        } onCancel: {
            Task { await self.resume(id) }
        }
        if Task.isCancelled {
            throw CancellationError()
        }
    }

    /// Ends every waiting sleep (the debounce interval passed).
    func advance() {
        let pending = waiting.values
        waiting.removeAll()
        for continuation in pending {
            continuation.resume()
        }
    }

    private func suspend(_ id: UUID) async {
        await withCheckedContinuation { continuation in
            waiting[id] = continuation
        }
    }

    private func resume(_ id: UUID) {
        waiting.removeValue(forKey: id)?.resume()
    }
}
