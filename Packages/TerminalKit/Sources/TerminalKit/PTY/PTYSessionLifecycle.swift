import CoreKit
import Darwin
import Dispatch
import os

/// How one PTY child ends, with ADR 0018 semantics (TE-PTY-10).
///
/// Three paths race through one lock-protected "ending claimed" flag, so the child is waited for exactly once:
/// - **natural exit:** a `DispatchSource` process source (`.exit`) fires → the PID is reaped through
///   `ChildProcessReaper` → the reader may drain until it ends (end of file) or `PTYTiming.outputDrainTimeout`
///   passes, then it is stopped → `onExit` once.
/// - **`terminate()`:** non-blocking. Stops the reader, closes the writer, closes the master once the reader has
///   left its loop (the kernel hangs up the slave), sends SIGTERM, reaps (SIGKILL after the reaper's grace period),
///   then `onExit` once.
/// - **`abandon()`** (the owner's `deinit`): SIGHUP + SIGTERM, `reapDetached`, the same I/O shutdown; `onExit` is not
///   called.
///
/// Holds no reference to its owner; the process source's handler holds this object only weakly.
final class PTYSessionLifecycle: Sendable {
    let pid: pid_t
    private let master: PTYMasterDevice
    private let reader: PTYReader
    private let writer: PTYWriter
    private let reaper: ChildProcessReaper
    private let logger: Logger
    private let onExit: @Sendable (TerminalExitStatus) -> Void
    private let queue: DispatchQueue
    private let exitSource: any DispatchSourceProcess
    private let endingClaimed = OSAllocatedUnfairLock(initialState: false)

    init(
        child: PTYChildProcess,
        reader: PTYReader,
        writer: PTYWriter,
        reaper: ChildProcessReaper,
        logger: Logger,
        onExit: @escaping @Sendable (TerminalExitStatus) -> Void
    ) {
        pid = child.pid
        master = child.master
        self.reader = reader
        self.writer = writer
        self.reaper = reaper
        self.logger = logger
        self.onExit = onExit
        let queue = DispatchQueue(label: "TerminalKit.PTYSessionLifecycle")
        self.queue = queue
        exitSource = DispatchSource.makeProcessSource(identifier: child.pid, eventMask: .exit, queue: queue)
        exitSource.setEventHandler { [weak self] in
            self?.childExited()
        }
        exitSource.activate()
    }

    /// `false` once the child exited or the session was terminated or abandoned.
    var isRunning: Bool {
        !endingClaimed.withLock { $0 }
    }

    func terminate() {
        guard claimEnding() else {
            return
        }
        shutDownInputOutput()
        kill(pid, SIGTERM)
        Task {
            let rawStatus = await reaper.reap(pid: pid)
            await finish(rawStatus: rawStatus)
        }
    }

    /// For the owner's `deinit`: ends and reaps the child in the background; `onExit` is not called.
    func abandon() {
        guard claimEnding() else {
            return
        }
        shutDownInputOutput()
        kill(pid, SIGHUP)
        kill(pid, SIGTERM)
        reaper.reapDetached(pid: pid)
    }

    /// Runs on `queue` when the process source reports the exit.
    private func childExited() {
        guard claimEnding() else {
            return
        }
        Task {
            let rawStatus = await reaper.reap(pid: pid)
            await finish(rawStatus: rawStatus)
        }
    }

    /// Returns `true` for the one caller that may end the child; cancels the process source.
    private func claimEnding() -> Bool {
        let claimed = endingClaimed.withLock { claimed in
            defer { claimed = true }
            return !claimed
        }
        if claimed {
            exitSource.cancel()
        }
        return claimed
    }

    /// After the reap: gives the reader until `outputDrainTimeout` to end on its own, shuts the I/O down, reports.
    private func finish(rawStatus: Int32?) async {
        let drained = await readerEnded(within: PTYTiming.outputDrainTimeout)
        if !drained {
            logger.debug("PTY output still open after the shell exited; stopping the reader")
        }
        shutDownInputOutput()
        onExit(WaitStatus.decode(rawStatus))
    }

    /// Stops the reader and the writer; the master is closed once the reader has left its loop. Idempotent.
    private func shutDownInputOutput() {
        reader.stop()
        writer.close()
        let master = master
        reader.whenEnded(on: queue) {
            master.close()
        }
    }

    /// `true` when the reader ends within `timeout`, `false` when the timeout passes first.
    private func readerEnded(within timeout: Duration) async -> Bool {
        let queue = queue
        let reader = reader
        return await withCheckedContinuation { continuation in
            let resumed = OSAllocatedUnfairLock(initialState: false)
            let resumeOnce: @Sendable (Bool) -> Void = { value in
                let first = resumed.withLock { resumed in
                    defer { resumed = true }
                    return !resumed
                }
                if first {
                    continuation.resume(returning: value)
                }
            }
            reader.whenEnded(on: queue) { resumeOnce(true) }
            queue.asyncAfter(deadline: .now() + Self.seconds(timeout)) { resumeOnce(false) }
        }
    }

    private static func seconds(_ duration: Duration) -> Double {
        let (seconds, attoseconds) = duration.components
        return Double(seconds) + Double(attoseconds) / attosecondsPerSecond
    }

    private static let attosecondsPerSecond = 1e18
}
