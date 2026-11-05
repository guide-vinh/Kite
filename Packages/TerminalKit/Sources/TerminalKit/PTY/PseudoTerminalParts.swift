import Darwin
import os

/// The pieces `PseudoTerminal.start` builds on its background queue: the spawned child (with its master), the writer
/// and the running reader.
///
/// Order: open the master (one retry on `EAGAIN`), spawn (termios defaults and size first; the master is closed if
/// the spawn fails), then the writer's descriptor and the reader's wake pipe. If one of those last two fails the
/// child is already running: it is hung up, sent SIGTERM and reaped in the background, and nothing stays open.
struct PseudoTerminalParts: Sendable {
    let child: PTYChildProcess
    let writer: PTYWriter
    let reader: PTYReader

    /// Blocking (spawn waits for `execve`); runs on a background queue only.
    static func make(
        _ request: PTYSpawnRequest,
        windowSize: PTYWindowSize,
        reaper: ChildProcessReaper,
        logger: Logger,
        onOutput: @escaping @Sendable (UnsafeRawBufferPointer) -> Void,
        launcher: PseudoTerminal.Launcher
    ) throws(PTYError) -> PseudoTerminalParts {
        let master = try PTYMasterDevice()
        let child = try launcher(request, windowSize, master)
        let writer: PTYWriter
        do {
            writer = try PTYWriter(master: child.master, logger: logger)
        } catch {
            abandon(child, reaper: reaper)
            throw error
        }
        do {
            let reader = try PTYReader(master: child.master, logger: logger, onOutput: onOutput)
            return PseudoTerminalParts(child: child, writer: writer, reader: reader)
        } catch {
            writer.close()
            abandon(child, reaper: reaper)
            throw error
        }
    }

    /// Ends a child whose session could not be completed (ADR 0018 `deinit` semantics; no `onExit`).
    private static func abandon(_ child: PTYChildProcess, reaper: ChildProcessReaper) {
        child.master.close()
        kill(child.pid, SIGHUP)
        kill(child.pid, SIGTERM)
        reaper.reapDetached(pid: child.pid)
    }
}
