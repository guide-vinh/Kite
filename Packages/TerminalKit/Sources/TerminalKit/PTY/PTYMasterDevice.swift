import Darwin
import os
import PTYSpawnSupport

/// The master side of a pseudo-terminal, opened with `posix_openpt` (TE-PTY-01).
///
/// The open goes through `kite_pty_open_master` (target `PTYSpawnSupport`), which serializes every master open of
/// the process: concurrent opens of `/dev/ptmx` on macOS intermittently fail with the kernel-internal code -6
/// (T2 Fix round 2). The `errno` is captured there right after the call, so `PTYError` always carries a real one.
/// An open that reports `EAGAIN` is retried once (`PTYLimits.masterOpenAttempts`; ADR 0031 D2 update: an open
/// outside that lock, e.g. another library's `forkpty`, can still hit the race).
///
/// - `O_NOCTTY`: Kite never acquires the PTY as its own controlling terminal.
/// - `O_CLOEXEC`: the master never leaks into any child process (set atomically at open).
/// - Kite opens the slave only briefly, with `O_NOCTTY`, around the spawn. The child inherits that descriptor and
///   makes the slave its controlling terminal with `ioctl(TIOCSCTTY)` in `kite_pty_spawn` (target `PTYSpawnSupport`).
///
/// `close()` is idempotent and also runs in `deinit`, so the descriptor is closed exactly once on every path. It runs
/// under the same lock as `withOpenDescriptor`, so no caller ever uses a closed (or reused) descriptor number.
final class PTYMasterDevice: Sendable {
    /// Opens a master: `(flags, &errno) -> descriptor or -1`; the shape of `kite_pty_open_master`.
    typealias Opener = @Sendable (Int32, UnsafeMutablePointer<Int32>) -> Int32

    /// The real open: `kite_pty_open_master` (serialized, negative codes reported as `EAGAIN`).
    static let systemOpener: Opener = { flags, error in
        kite_pty_open_master(flags, error)
    }

    let descriptor: Int32
    /// The slave device path from `ptsname_r`.
    let slavePath: String
    private let closed = OSAllocatedUnfairLock(initialState: false)

    /// - Parameter open: the master open function; tests inject one to simulate `EAGAIN`.
    init(open: Opener = systemOpener) throws(PTYError) {
        let descriptor = try Self.openMaster(using: open)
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
        let descriptor = descriptor
        closed.withLock { isClosed in
            guard !isClosed else {
                return
            }
            isClosed = true
            Darwin.close(descriptor)
        }
    }

    /// Runs `body` with the descriptor while holding the lock that guards `close()`; returns `nil` (without running
    /// `body`) once the master is closed.
    func withOpenDescriptor<Value: Sendable>(
        _ body: @Sendable (Int32) throws(PTYError) -> Value
    ) throws(PTYError) -> Value? {
        let descriptor = descriptor
        let outcome: Result<Value, PTYError>? = closed.withLock { isClosed in
            isClosed ? nil : Result { () throws(PTYError) in try body(descriptor) }
        }
        return try outcome?.get()
    }

    /// A close-on-exec duplicate of the master (`F_DUPFD_CLOEXEC`), taken under the close lock; `nil` once closed.
    /// The caller owns and closes the duplicate.
    func duplicate() throws(PTYError) -> Int32? {
        try withOpenDescriptor { descriptor throws(PTYError) in
            let duplicate = fcntl(descriptor, F_DUPFD_CLOEXEC, 0)
            guard duplicate >= 0 else {
                throw .callFailed(call: "fcntl(F_DUPFD_CLOEXEC)", code: errno)
            }
            return duplicate
        }
    }

    /// Opens the slave for Kite's own short use (termios defaults and the size before the spawn): `O_NOCTTY` so Kite
    /// never acquires it, `O_CLOEXEC` so it never reaches a child. The caller closes it.
    func openSlaveWithoutControllingTerminal() throws(PTYError) -> Int32 {
        let slave = open(slavePath, O_RDWR | O_NOCTTY | O_CLOEXEC)
        guard slave >= 0 else {
            throw .callFailed(call: "open(slave)", code: errno)
        }
        return slave
    }

    /// Calls `open` up to `PTYLimits.masterOpenAttempts` times, retrying only after `EAGAIN`.
    private static func openMaster(using open: Opener) throws(PTYError) -> Int32 {
        var openError: Int32 = 0
        for _ in 0 ..< PTYLimits.masterOpenAttempts {
            let descriptor = open(O_RDWR | O_NOCTTY | O_CLOEXEC, &openError)
            if descriptor >= 0 {
                return descriptor
            }
            guard openError == EAGAIN else {
                break
            }
        }
        throw .callFailed(call: "posix_openpt", code: openError)
    }

    /// `grantpt` + `unlockpt`, then the slave's path via `ptsname_r`.
    private static func unlockSlave(of descriptor: Int32) throws(PTYError) -> String {
        guard grantpt(descriptor) == 0 else {
            throw .callFailed(call: "grantpt", code: errno)
        }
        guard unlockpt(descriptor) == 0 else {
            throw .callFailed(call: "unlockpt", code: errno)
        }
        var name = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard ptsname_r(descriptor, &name, name.count) == 0 else {
            throw .callFailed(call: "ptsname_r", code: errno)
        }
        return String(decoding: name.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
