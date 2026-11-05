import Darwin
import Dispatch
import Foundation
import os

/// Reads a PTY master on one dedicated thread (never main, never a Dispatch worker) and hands every chunk to
/// `onOutput` synchronously on that thread (TE-PTY-07, TE-PTY-08, ADR 0031 D2).
///
/// Backpressure: the thread does not read again until `onOutput` returns, so when the consumer is slow the kernel's
/// PTY buffer fills and the program writing to the terminal blocks in `write`.
///
/// The master is `O_NONBLOCK` (`PTYWriter` sets the flag, which the open file shares), so the loop waits in `poll` on
/// the master and on a close-on-exec wake pipe, then reads at most `PTYLimits.readChunk` bytes into one reused
/// buffer. `EINTR`/`EAGAIN` → poll again; end of file or an error such as `EIO` (no process holds the slave any
/// more) → the reader ends. `stop()` writes one byte to the wake pipe. The thread closes the pipe when it ends; it
/// never closes the master (the owner does that once `hasEnded`, so no descriptor is closed while it is polled).
final class PTYReader: Sendable {
    private enum Pipe {
        static let readEnd = 0
        static let writeEnd = 1
        static let wakeByte: UInt8 = 1
    }

    private let master: PTYMasterDevice
    private let logger: Logger
    private let onOutput: @Sendable (UnsafeRawBufferPointer) -> Void
    /// The wake pipe's ends (internal for the descriptor-leak tests; the thread closes both when it ends).
    let wakeReadEnd: Int32
    let wakeWriteDescriptor: Int32
    /// The wake pipe's write end while it is open; `nil` once the thread closed it.
    private let wakeWriteEnd: OSAllocatedUnfairLock<Int32?>
    private let ended = OSAllocatedUnfairLock(initialState: false)
    /// Entered at creation, left when the thread has ended.
    private let running = DispatchGroup()

    /// Creates the wake pipe and starts the thread.
    init(
        master: PTYMasterDevice,
        logger: Logger,
        onOutput: @escaping @Sendable (UnsafeRawBufferPointer) -> Void
    ) throws(PTYError) {
        let ends = try Self.makeWakePipe()
        self.master = master
        self.logger = logger
        self.onOutput = onOutput
        wakeReadEnd = ends.read
        wakeWriteDescriptor = ends.write
        wakeWriteEnd = OSAllocatedUnfairLock(initialState: ends.write)
        running.enter()
        let thread = Thread { self.run() }
        thread.name = "TerminalKit.PTYReader"
        thread.qualityOfService = .userInitiated
        thread.start()
    }

    /// The thread has left its loop and closed the wake pipe.
    var hasEnded: Bool {
        ended.withLock { $0 }
    }

    /// Asks the thread to end; returns at once. Idempotent; does nothing once the thread has ended.
    func stop() {
        wakeWriteEnd.withLock { descriptor in
            guard let descriptor else {
                return
            }
            var byte = Pipe.wakeByte
            // The pipe is non-blocking; if it is full a wake byte is already waiting, so a short write is harmless.
            _ = Darwin.write(descriptor, &byte, MemoryLayout<UInt8>.size)
        }
    }

    /// Runs `work` on `queue` once the thread has ended (at once if it already has).
    func whenEnded(on queue: DispatchQueue, _ work: @escaping @Sendable () -> Void) {
        running.notify(queue: queue, execute: work)
    }

    private func run() {
        let buffer = UnsafeMutableRawBufferPointer.allocate(
            byteCount: PTYLimits.readChunk,
            alignment: MemoryLayout<UInt8>.alignment
        )
        let reason = readUntilEnd(into: buffer)
        buffer.deallocate()
        logger.debug("PTY reader ended: \(reason, privacy: .public)")
        Darwin.close(wakeReadEnd)
        wakeWriteEnd.withLock { descriptor in
            if let descriptor {
                Darwin.close(descriptor)
            }
            descriptor = nil
        }
        ended.withLock { $0 = true }
        running.leave()
    }

    /// The loop; returns why it ended (no content, only a reason and an error number).
    private func readUntilEnd(into buffer: UnsafeMutableRawBufferPointer) -> String {
        let descriptor = master.descriptor
        var descriptors = [
            pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0),
            pollfd(fd: wakeReadEnd, events: Int16(POLLIN), revents: 0),
        ]
        let hangUp = Int16(POLLHUP | POLLERR | POLLNVAL)
        while true {
            descriptors[0].revents = 0
            descriptors[1].revents = 0
            guard poll(&descriptors, nfds_t(descriptors.count), -1) >= 0 else {
                if errno == EINTR || errno == EAGAIN {
                    continue
                }
                return "poll errno \(errno)"
            }
            if descriptors[1].revents != 0 {
                return "stopped"
            }
            guard descriptors[0].revents != 0 else {
                continue
            }
            let count = read(descriptor, buffer.baseAddress, buffer.count)
            if count > 0 {
                onOutput(UnsafeRawBufferPointer(rebasing: buffer[..<count]))
            } else if count == 0 {
                return "end of file"
            } else if errno == EINTR || errno == EAGAIN, descriptors[0].revents & hangUp == 0 {
                continue
            } else {
                return "read errno \(errno)"
            }
        }
    }

    /// A pipe whose ends are close-on-exec, with a non-blocking write end (so `stop()` never blocks).
    private static func makeWakePipe() throws(PTYError) -> (read: Int32, write: Int32) {
        var ends: [Int32] = [-1, -1]
        guard pipe(&ends) == 0 else {
            throw .callFailed(call: "pipe", code: errno)
        }
        let configured = fcntl(ends[Pipe.readEnd], F_SETFD, FD_CLOEXEC) == 0
            && fcntl(ends[Pipe.writeEnd], F_SETFD, FD_CLOEXEC) == 0
            && fcntl(ends[Pipe.writeEnd], F_SETFL, O_NONBLOCK) == 0
        guard configured else {
            let code = errno
            Darwin.close(ends[Pipe.readEnd])
            Darwin.close(ends[Pipe.writeEnd])
            throw .callFailed(call: "fcntl(F_SETFD)", code: code)
        }
        return (ends[Pipe.readEnd], ends[Pipe.writeEnd])
    }
}
