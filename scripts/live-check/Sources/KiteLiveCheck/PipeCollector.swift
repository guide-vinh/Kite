import Foundation

/// Collects everything written to a pipe on a background queue, so a chatty tool never blocks on a full pipe.
final class PipeCollector: @unchecked Sendable {
    // @unchecked: `buffer` is only touched under `lock`; `pipe` is set once in init.
    let pipe = Pipe()
    private let lock = NSLock()
    private var buffer = Data()
    private let finished = DispatchSemaphore(value: 0)

    init() {
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            guard let self else { return }
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                finished.signal()
            } else {
                lock.withLock { buffer.append(chunk) }
            }
        }
    }

    /// Waits (on a background queue) until the writer closed the pipe, then returns the text.
    func text() async -> String {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                self.finished.wait()
                let data = self.lock.withLock { self.buffer }
                continuation.resume(returning: String(decoding: data, as: UTF8.self))
            }
        }
    }
}
