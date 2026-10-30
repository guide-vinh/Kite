import Foundation
import os

/// Reads a pipe to EOF on a GCD thread (never on Swift's cooperative pool), so a chatty child
/// cannot fill the pipe buffer and deadlock while the other stream is being read.
enum PipeDrain {
    /// - Parameters:
    ///   - limit: the most bytes kept (`nil`: read to EOF). On reaching it reading stops, the read end is closed (a
    ///     child that keeps writing gets `EPIPE`/`SIGPIPE`) and `onLimit` is called once, on the drain's thread.
    ///   - chunkSize: bytes asked for per read when `limit` is set.
    static func start(
        _ handle: FileHandle,
        limit: Int? = nil,
        chunkSize: Int = ProcessKitLimits.outputReadChunkBytes,
        logger: Logger,
        onLimit: @escaping @Sendable () -> Void = {}
    ) -> AsyncOneShot<PipeOutput> {
        let result = AsyncOneShot<PipeOutput>()
        DispatchQueue.global(qos: .utility).async {
            do {
                if let limit {
                    try result.fulfill(read(handle, limit: limit, chunkSize: chunkSize, onLimit: onLimit))
                } else {
                    try result.fulfill(PipeOutput(data: handle.readToEnd() ?? Data(), reachedLimit: false))
                }
            } catch {
                logger.error("Reading process output failed: \(error.localizedDescription, privacy: .private)")
                result.fulfill(PipeOutput(data: Data(), reachedLimit: false))
            }
        }
        return result
    }

    private static func read(
        _ handle: FileHandle,
        limit: Int,
        chunkSize: Int,
        onLimit: @Sendable () -> Void
    ) throws -> PipeOutput {
        var collected = Data()
        while collected.count < limit {
            guard let chunk = try handle.read(upToCount: min(chunkSize, limit - collected.count)), !chunk.isEmpty else {
                return PipeOutput(data: collected, reachedLimit: false)
            }
            collected.append(chunk)
        }
        // A close failure leaves the pipe to be closed when the handle is released; the child is terminated anyway.
        try? handle.close()
        onLimit()
        return PipeOutput(data: collected, reachedLimit: true)
    }
}
