import CoreKit
import Darwin
import Dispatch
import os

/// Sends input to a PTY without ever blocking the caller (TE-PTY-09, ADR 0031 D2).
///
/// The writer owns a close-on-exec duplicate of the master in `O_NONBLOCK` mode. (The flag belongs to the open file,
/// so the master's other descriptors are non-blocking too; `PTYReader` polls instead of blocking in `read`.)
///
/// - `send` writes directly only when nothing is pending, so input order is kept. What the PTY does not accept goes
///   to a FIFO, and a `DispatchSourceWrite` on a private serial queue drains it whenever the PTY is writable; the
///   source is cancelled as soon as the FIFO is empty.
/// - The FIFO is capped at `PTYLimits.maxPendingInput`: input that would exceed it is refused **whole**
///   (`TerminalError.pendingInputLimitReached`), nothing of it is sent.
/// - When the PTY reports an error (`EIO`/`EPIPE`: the other side is gone) the FIFO is dropped and later input is
///   ignored; only the error number is logged, never the bytes.
/// - The descriptor is closed by `close()` once no source is registered on it any more.
final class PTYWriter: Sendable {
    /// The writer's own duplicate of the master (internal for the descriptor-leak tests).
    let descriptor: Int32
    private let maxPendingInput: Int
    private let queue: DispatchQueue
    private let logger: Logger
    private let state = OSAllocatedUnfairLock(initialState: PTYWriterState())

    /// Duplicates `master` (taken under its close lock) and makes it non-blocking.
    init(master: PTYMasterDevice, logger: Logger, maxPendingInput: Int = PTYLimits.maxPendingInput) throws(PTYError) {
        guard let descriptor = try master.duplicate() else {
            throw .callFailed(call: "fcntl(F_DUPFD_CLOEXEC)", code: EBADF)
        }
        let flags = fcntl(descriptor, F_GETFL)
        guard flags >= 0, fcntl(descriptor, F_SETFL, flags | O_NONBLOCK) == 0 else {
            let code = errno
            Darwin.close(descriptor)
            throw .callFailed(call: "fcntl(F_SETFL)", code: code)
        }
        self.descriptor = descriptor
        self.maxPendingInput = maxPendingInput
        self.logger = logger
        queue = DispatchQueue(label: "TerminalKit.PTYWriter", qos: .userInitiated)
    }

    /// Bytes waiting for the PTY.
    var pendingByteCount: Int {
        state.withLock { $0.pending.count }
    }

    /// Sends `bytes` after everything already pending. Never blocks.
    ///
    /// - Throws: `.pendingInputLimitReached` when the pending bytes plus `bytes` would exceed the cap; then nothing
    ///   of `bytes` is sent. After `close()` or a PTY error the input is silently dropped.
    func send(_ bytes: [UInt8]) throws(TerminalError) {
        guard !bytes.isEmpty else {
            return
        }
        let outcome = state.withLock { state in
            enqueue(bytes, state: &state)
        }
        switch outcome {
        case .accepted:
            return
        case .refused:
            throw .pendingInputLimitReached
        case .ignored:
            logger.debug("PTY input dropped: the terminal no longer accepts input")
        case let .failed(code):
            logger.debug("PTY input stopped: errno \(code, privacy: .public)")
        }
    }

    /// Drops what is pending and stops sending; the descriptor is closed once no write source uses it. Idempotent.
    func close() {
        state.withLock { state in
            shutDown(&state)
        }
    }

    private enum SendOutcome: Sendable {
        case accepted
        case refused
        case ignored
        case failed(Int32)
    }

    /// Runs under the lock.
    private func enqueue(_ bytes: [UInt8], state: inout PTYWriterState) -> SendOutcome {
        guard !state.isClosed else {
            return .ignored
        }
        guard state.pending.count + bytes.count <= maxPendingInput else {
            return .refused
        }
        var written = 0
        if state.pending.isEmpty {
            let result = bytes.withUnsafeBytes { Self.writeAvailable($0, to: descriptor) }
            if let failure = result.failure {
                shutDown(&state)
                return .failed(failure)
            }
            written = result.written
        }
        if written < bytes.count {
            state.pending.append(bytes[written...])
            armSourceIfNeeded(&state)
        }
        return .accepted
    }

    /// Runs on `queue` when the PTY is writable.
    private func drainPending() {
        let failure: Int32? = state.withLock { state in
            guard !state.isClosed, state.source != nil else {
                return nil
            }
            let result = state.pending.withBytes { Self.writeAvailable($0, to: descriptor) }
            if let failure = result.failure {
                shutDown(&state)
                return failure
            }
            state.pending.removeFirst(result.written)
            if state.pending.isEmpty {
                state.source?.cancel()
                state.source = nil
            }
            return nil
        }
        if let failure {
            logger.debug("PTY input stopped: errno \(failure, privacy: .public)")
        }
    }

    /// Runs under the lock.
    private func armSourceIfNeeded(_ state: inout PTYWriterState) {
        guard state.source == nil else {
            return
        }
        let source = DispatchSource.makeWriteSource(fileDescriptor: descriptor, queue: queue)
        // Strong captures: the source keeps the writer alive until it is cancelled, which always happens (empty FIFO,
        // `close()`, or a PTY error), and libdispatch releases both handlers after cancellation.
        source.setEventHandler { self.drainPending() }
        source.setCancelHandler { self.sourceCancelled() }
        state.source = source
        state.liveSources += 1
        source.activate()
    }

    /// Runs on `queue` after a source's cancellation is complete.
    private func sourceCancelled() {
        state.withLock { state in
            state.liveSources -= 1
            closeDescriptorIfUnused(&state)
        }
    }

    /// Runs under the lock.
    private func shutDown(_ state: inout PTYWriterState) {
        state.isClosed = true
        state.pending.removeAll()
        state.source?.cancel()
        state.source = nil
        closeDescriptorIfUnused(&state)
    }

    /// Runs under the lock.
    private func closeDescriptorIfUnused(_ state: inout PTYWriterState) {
        guard state.isClosed, state.liveSources == 0, state.descriptorIsOpen else {
            return
        }
        state.descriptorIsOpen = false
        Darwin.close(descriptor)
    }

    /// Writes as much of `bytes` as the PTY takes now. `failure` is the `errno` of an error other than
    /// `EAGAIN` (the PTY is full) or `EINTR` (retried).
    private static func writeAvailable(_ bytes: UnsafeRawBufferPointer, to descriptor: Int32) -> (
        written: Int,
        failure: Int32?
    ) {
        var offset = 0
        while offset < bytes.count {
            let count = Darwin.write(descriptor, bytes.baseAddress?.advanced(by: offset), bytes.count - offset)
            if count > 0 {
                offset += count
            } else if count < 0, errno == EINTR {
                continue
            } else if count < 0, errno == EAGAIN {
                break
            } else {
                return (offset, count < 0 ? errno : EIO)
            }
        }
        return (offset, nil)
    }
}
