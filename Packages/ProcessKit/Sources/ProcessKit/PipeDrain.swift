import Foundation
import os

/// Reads a pipe to EOF on a GCD thread (never on Swift's cooperative pool), so a chatty child
/// cannot fill the pipe buffer and deadlock while the other stream is being read.
enum PipeDrain {
    static func start(_ handle: FileHandle, logger: Logger) -> AsyncOneShot<Data> {
        let result = AsyncOneShot<Data>()
        DispatchQueue.global(qos: .utility).async {
            do {
                try result.fulfill(handle.readToEnd() ?? Data())
            } catch {
                logger.error("Reading process output failed: \(error.localizedDescription, privacy: .private)")
                result.fulfill(Data())
            }
        }
        return result
    }
}
