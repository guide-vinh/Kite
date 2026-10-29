import CoreKit
import Darwin
import Dispatch
import Foundation
import os

/// Feeds bytes to a child's stdin through a pipe, on a GCD queue (never Swift's cooperative pool) and
/// concurrently with the stdout/stderr drains, so large input and large output cannot deadlock each other.
///
/// The parent's write end has `F_SETNOSIGPIPE` set before anything is written: a child that exits without
/// reading makes the write fail with `EPIPE` instead of killing the app with `SIGPIPE`. Write errors never
/// affect the result (the child's exit status decides); they are logged at debug level without content.
/// `stop()` abandons a pending write, so the feeder never outlives the run that owns it.
final class StandardInputFeeder: Sendable {
    /// Assigned to `Process.standardInput`; `Process` closes the parent's copy of the read end at launch.
    let pipe: Pipe
    private let logger: Logger
    private let queue = DispatchQueue(label: "ProcessKit.StandardInputFeeder", qos: .utility)
    private let channel = OSAllocatedUnfairLock<DispatchIO?>(initialState: nil)

    /// - Throws: `.launchFailed` if the write end cannot be protected against `SIGPIPE`.
    init(executable: URL, logger: Logger) throws(ProcessError) {
        pipe = Pipe()
        self.logger = logger
        guard fcntl(pipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1) == 0 else {
            let reason = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO).localizedDescription
            throw .launchFailed(executable: executable, reason: reason)
        }
    }

    /// Starts writing `data`, then closes the write end. Call once, after the child was launched.
    func start(writing data: Data) {
        let writeEnd = pipe.fileHandleForWriting
        let logger = logger
        let io = DispatchIO(
            type: .stream, fileDescriptor: writeEnd.fileDescriptor, queue: queue,
            cleanupHandler: { _ in Self.close(writeEnd, logger: logger) }
        )
        channel.withLock { $0 = io }
        let payload = data.withUnsafeBytes { DispatchData(bytes: $0) }
        io.write(offset: 0, data: payload, queue: queue) { done, _, error in
            guard done else { return }
            if error != 0 {
                logger.debug("stdin closed early (errno \(error, privacy: .public))")
            }
            io.close()
        }
    }

    /// Abandons any pending write and closes the write end. Safe to call more than once or before `start`.
    func stop() {
        let io = channel.withLock { state -> DispatchIO? in
            defer { state = nil }
            return state
        }
        io?.close(flags: .stop)
    }

    private static func close(_ handle: FileHandle, logger: Logger) {
        do {
            try handle.close()
        } catch {
            logger.debug("Closing stdin failed")
        }
    }
}
