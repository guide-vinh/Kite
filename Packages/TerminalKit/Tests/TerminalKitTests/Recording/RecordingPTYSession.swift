import Darwin
@testable import TerminalKit

/// One child spawned by `PTYSpawner` for the recorder, with timestamped, non-blocking reads of its master.
///
/// Nothing blocks a thread: the master is read only after `poll` with a zero timeout reports it readable (or hung
/// up), and the child is waited for with `waitpid(WNOHANG)`; every wait sleeps `RecordingTiming.pollInterval` between
/// checks and is bounded. `terminate()` closes the master, SIGKILLs only this child's own process group if it is
/// still running, and reaps it.
final class RecordingPTYSession {
    private let child: PTYChildProcess
    private let clock = ContinuousClock()
    private let start: ContinuousClock.Instant
    /// Output and resize events in the order they happened.
    private(set) var events: [TermRecordingEvent] = []
    /// Every byte read so far.
    private(set) var output: [UInt8] = []
    /// The raw `waitpid` status once the child is reaped.
    private(set) var exitStatus: Int32?
    private var reachedEndOfOutput = false

    init(_ request: PTYSpawnRequest, size: TermRecordingSize) throws {
        child = try PTYSpawner().launch(request, windowSize: PTYWindowSize(rows: size.rows, columns: size.columns))
        start = clock.now
    }

    private var master: Int32 {
        child.master.descriptor
    }

    /// Milliseconds since the spawn.
    private var elapsedMilliseconds: Int {
        let components = (clock.now - start).components
        return Int(components.seconds) * Self.millisecondsPerSecond
            + Int(components.attoseconds / Self.attosecondsPerMillisecond)
    }

    private static let millisecondsPerSecond = 1000
    private static let attosecondsPerMillisecond: Int64 = 1_000_000_000_000_000

    /// Reads everything the master has right now, one `.output` event per read.
    func pump() throws {
        guard !reachedEndOfOutput, !child.master.isClosed else {
            return
        }
        var chunk = [UInt8](repeating: 0, count: RecordingLimits.readChunkSize)
        var descriptor = pollfd(fd: master, events: Int16(POLLIN), revents: 0)
        while poll(&descriptor, 1, 0) > 0, descriptor.revents & Int16(POLLIN | POLLHUP | POLLERR) != 0 {
            let count = chunk.withUnsafeMutableBytes { read(master, $0.baseAddress, $0.count) }
            if count < 0, errno == EINTR {
                continue
            }
            guard count > 0 else {
                // 0 or EIO: every slave descriptor is closed (the child and its children are gone).
                reachedEndOfOutput = true
                return
            }
            let bytes = Array(chunk.prefix(count))
            output += bytes
            events.append(.output(milliseconds: elapsedMilliseconds, bytes: bytes))
            guard output.count <= RecordingLimits.maximumRecordingBytes else {
                throw SessionRecorderError.recordingTooLarge
            }
        }
    }

    /// Writes all of `bytes` to the master, as typed input.
    func write(_ bytes: [UInt8]) throws {
        var offset = 0
        while offset < bytes.count {
            let written = bytes[offset...].withUnsafeBytes { Darwin.write(master, $0.baseAddress, $0.count) }
            if written < 0, errno == EINTR {
                continue
            }
            guard written > 0 else {
                throw SessionRecorderError.writeFailed(errno)
            }
            offset += written
        }
    }

    /// Applies `size` to the master (the kernel sends `SIGWINCH`) and records an `r` event.
    func resize(to size: TermRecordingSize) throws {
        try pump()
        try PTYWindowSize(rows: size.rows, columns: size.columns).apply(to: master)
        events.append(.resize(milliseconds: elapsedMilliseconds, size: size))
    }

    /// Waits until `text` appears in the output at or after byte `offset`; returns the end offset of the match.
    /// Throws `outputTimedOut` after `timeout`.
    func waitForOutput(_ text: String, after offset: Int, timeout: Duration) async throws -> Int {
        let needle = Array(text.utf8)
        var matchEnd: Int?
        let found = try await pollOutput(for: timeout) {
            matchEnd = ByteSearch.endOfFirstMatch(of: needle, in: output, from: offset)
            return matchEnd != nil
        }
        guard found, let matchEnd else {
            throw SessionRecorderError.outputTimedOut(text)
        }
        return matchEnd
    }

    /// Sleeps for `duration` while keeping the output read.
    func pause(_ duration: Duration) async throws {
        _ = try await pollOutput(for: duration) { false }
    }

    /// Waits for the child to exit, reaps it and reads what is left; returns the raw `waitpid` status.
    func waitForExit(timeout: Duration = RecordingTiming.exitTimeout) async throws -> Int32 {
        let exited = try await pollOutput(for: timeout) { reapIfExited() }
        guard exited, let exitStatus else {
            throw SessionRecorderError.exitTimedOut
        }
        try pump()
        return exitStatus
    }

    /// Closes the master; if the child is still running, SIGKILLs its own process group (and only that) and reaps
    /// it. Returns `true` when the child is reaped.
    @discardableResult
    func terminate() async -> Bool {
        child.master.close()
        if !reapIfExited() {
            killpg(child.pid, SIGKILL)
        }
        // A cancelled sleep only shortens the wait; the reap result below is still checked.
        _ = try? await pollOutput(for: RecordingTiming.reapTimeout) { reapIfExited() }
        return exitStatus != nil
    }

    /// Reads output and checks `condition` every poll interval until it holds (`true`) or `duration` passes.
    private func pollOutput(for duration: Duration, until condition: () -> Bool) async throws -> Bool {
        let deadline = clock.now + duration
        while true {
            try pump()
            if condition() {
                return true
            }
            if clock.now >= deadline {
                return false
            }
            try await Task.sleep(for: RecordingTiming.pollInterval)
        }
    }

    private func reapIfExited() -> Bool {
        guard exitStatus == nil else {
            return true
        }
        var status: Int32 = 0
        guard waitpid(child.pid, &status, WNOHANG) == child.pid else {
            return false
        }
        exitStatus = status
        return true
    }
}
