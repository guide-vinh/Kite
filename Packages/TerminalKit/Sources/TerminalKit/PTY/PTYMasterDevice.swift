import Darwin
import os
import PTYSpawnSupport

/// The master side of a pseudo-terminal, opened with `posix_openpt` (TE-PTY-01).
///
/// The open goes through `kite_pty_open_master` (target `PTYSpawnSupport`), which serializes every master open of
/// the process: concurrent opens of `/dev/ptmx` on macOS intermittently fail with the kernel-internal code -6
/// (T2 Fix round 2). The `errno` is captured there right after the call, so `PTYError` always carries a real one.
///
/// - `O_NOCTTY`: Kite never acquires the PTY as its own controlling terminal.
/// - `O_CLOEXEC`: the master never leaks into any child process (set atomically at open).
/// - Kite opens the slave only briefly, with `O_NOCTTY`, around the spawn. The child inherits that descriptor and
///   makes the slave its controlling terminal with `ioctl(TIOCSCTTY)` in `kite_pty_spawn` (target `PTYSpawnSupport`).
///
/// `close()` is idempotent and also runs in `deinit`, so the descriptor is closed exactly once on every path.
final class PTYMasterDevice: Sendable {
    let descriptor: Int32
    /// The slave device path from `ptsname_r`.
    let slavePath: String
    private let closed = OSAllocatedUnfairLock(initialState: false)

    init() throws {
        var openError: Int32 = 0
        let descriptor = kite_pty_open_master(O_RDWR | O_NOCTTY | O_CLOEXEC, &openError)
        guard descriptor >= 0 else {
            throw PTYError.callFailed(call: "posix_openpt", code: openError)
        }
        do {
            slavePath = try Self.unlockSlave(of: descriptor)
        } catch {
            Darwin.close(descriptor)
            throw error
        }
        self.descriptor = descriptor
    }

    deinit {
        close()
    }

    var isClosed: Bool {
        closed.withLock { $0 }
    }

    /// Closes the master once; later calls do nothing.
    func close() {
        let shouldClose = closed.withLock { isClosed in
            defer { isClosed = true }
            return !isClosed
        }
        if shouldClose {
            Darwin.close(descriptor)
        }
    }

    /// Opens the slave for Kite's own short use (setting the size before the spawn; later termios defaults):
    /// `O_NOCTTY` so Kite never acquires it, `O_CLOEXEC` so it never reaches a child. The caller closes it.
    func openSlaveWithoutControllingTerminal() throws -> Int32 {
        let slave = open(slavePath, O_RDWR | O_NOCTTY | O_CLOEXEC)
        guard slave >= 0 else {
            throw PTYError.callFailed(call: "open(slave)", code: errno)
        }
        return slave
    }

    /// `grantpt` + `unlockpt`, then the slave's path via `ptsname_r`.
    private static func unlockSlave(of descriptor: Int32) throws -> String {
        guard grantpt(descriptor) == 0 else {
            throw PTYError.callFailed(call: "grantpt", code: errno)
        }
        guard unlockpt(descriptor) == 0 else {
            throw PTYError.callFailed(call: "unlockpt", code: errno)
        }
        var name = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard ptsname_r(descriptor, &name, name.count) == 0 else {
            throw PTYError.callFailed(call: "ptsname_r", code: errno)
        }
        return String(decoding: name.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
