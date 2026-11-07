import Dispatch
import Foundation

/// Blocks every free worker thread of the global dispatch pool, as the dispatch thread limit does when threads leak
/// (brief 32: window animations that never end left 64 workers blocked). Work queued meanwhile cannot start until
/// `release()`, which a watchdog thread (not a dispatch worker) also calls after `timeout`, so a test that waits on
/// such work fails late instead of hanging the suite.
final class WorkerPoolJam: @unchecked Sendable {
    /// More blocks than the dispatch thread limit (64), so none is left free.
    private static let blockCount = 96
    /// How long `isFull` waits for a probe block that must not start.
    private static let probeWait: TimeInterval = 0.3
    private let gate = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var released = false

    init(timeout: TimeInterval) {
        for _ in 0 ..< Self.blockCount {
            DispatchQueue.global(qos: .userInitiated).async { [gate] in
                gate.wait()
            }
        }
        Thread.detachNewThread { [weak self] in
            Thread.sleep(forTimeInterval: timeout)
            self?.release()
        }
    }

    /// Whether the pool is full: a block queued now does not start while the probe waits. Blocks the calling thread
    /// for at most the probe wait.
    func isFull() -> Bool {
        let started = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async {
            started.signal()
        }
        return started.wait(timeout: .now() + Self.probeWait) == .timedOut
    }

    func release() {
        lock.lock()
        defer { lock.unlock() }
        guard !released else {
            return
        }
        released = true
        for _ in 0 ..< Self.blockCount {
            gate.signal()
        }
    }

    deinit {
        release()
    }
}
