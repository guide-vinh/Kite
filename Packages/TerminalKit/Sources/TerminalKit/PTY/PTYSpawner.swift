import Darwin
import Foundation
import PTYSpawnSupport

/// Starts a child process on a new PTY so that the slave is the child's **controlling terminal** (TE-PTY-03).
///
/// Spawn method (ADR 0031 D2, fallback (a), approved in Q7): `posix_spawn` with `POSIX_SPAWN_SETSID` and the slave
/// opened by a file action does **not** make the slave the controlling terminal on macOS (the T2 round-A spike
/// measured `tcgetpgrp(master) == 0`, and Ctrl-C did not reach a spawned `sleep`). So the spawn goes through our own C
/// function `kite_pty_spawn` (target `PTYSpawnSupport`): `fork`, then in the child only async-signal-safe calls —
/// `setsid`, `ioctl(TIOCSCTTY)`, `dup2` 0/1/2, close every other descriptor, default signal handlers, empty mask,
/// `chdir`, `execve`. No `fork` from Swift. Every C buffer is prepared here before that call.
struct PTYSpawner: Sendable {
    /// Opens a new master, sets `windowSize` on it and spawns `request` on its slave.
    func launch(_ request: PTYSpawnRequest, windowSize: PTYWindowSize) throws(PTYError) -> PTYChildProcess {
        try launch(request, windowSize: windowSize, master: PTYMasterDevice())
    }

    /// Spawns `request` on the slave of `master`. On success the returned child owns `master`; on any failure
    /// `master` is closed before the error is thrown, so no descriptor leaks and no child is left running.
    func launch(
        _ request: PTYSpawnRequest,
        windowSize: PTYWindowSize,
        master: PTYMasterDevice
    ) throws(PTYError) -> PTYChildProcess {
        do {
            let pid = try spawn(request, windowSize: windowSize, master: master)
            return PTYChildProcess(master: master, pid: pid)
        } catch {
            master.close()
            throw error
        }
    }

    /// Prepares every C buffer, opens the slave for the duration of the spawn, applies the default terminal settings
    /// (`PTYTerminalSettings`, TE-PTY-05) and the size, then spawns.
    ///
    /// Kite's own slave descriptor is opened with `O_NOCTTY` and `O_CLOEXEC`, so Kite never acquires the terminal;
    /// Darwin also rejects `TIOCSWINSZ` on a master whose slave was never opened (`ENOTTY`).
    private func spawn(
        _ request: PTYSpawnRequest,
        windowSize: PTYWindowSize,
        master: PTYMasterDevice
    ) throws(PTYError) -> pid_t {
        let executablePath = request.executable.path(percentEncoded: false)
        let workingDirectory = request.workingDirectory.path(percentEncoded: false)
        guard ![executablePath, workingDirectory].contains(where: { $0.utf8.contains(0) }) else {
            throw .embeddedNUL
        }
        let arguments = try CStringArray(request.arguments)
        let environment = try CStringArray(request.environmentEntries)
        let slave = try master.openSlaveWithoutControllingTerminal()
        defer { close(slave) }
        try PTYTerminalSettings.applyDefaults(to: slave)
        try windowSize.apply(to: master.descriptor)
        var failure = KitePTYSpawnFailure()
        let pid = arguments.withPointer { argv in
            environment.withPointer { envp in
                kite_pty_spawn(executablePath, argv, envp, slave, workingDirectory, &failure)
            }
        }
        guard pid > 0 else {
            throw .callFailed(call: Self.callName(of: failure.stage), code: failure.error)
        }
        return pid
    }

    /// The Darwin call behind each step of `kite_pty_spawn`.
    private static func callName(of stage: KitePTYSpawnStage) -> String {
        switch stage {
        case .none: "kite_pty_spawn"
        case .pipe: "pipe"
        case .fork: "fork"
        case .setsid: "setsid"
        case .controllingTerminal: "ioctl(TIOCSCTTY)"
        case .duplicateDescriptors: "dup2"
        case .changeDirectory: "chdir"
        case .execute: "execve"
        }
    }
}
