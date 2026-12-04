import CoreKit
import Darwin
import Dispatch
import Foundation
import os

/// One child process on its own PTY: the master, the child, one reader thread, one writer and one exit path
/// (ADR 0031 D2; TE-PTY-01…11). The later `PTYTerminalSession` (T10) drives it; nothing in the app uses it yet.
///
/// - `start` opens the master, applies the termios defaults and the size, and spawns — on a background queue, never
///   on the caller's thread.
/// - Output: `onOutput` runs synchronously on the reader thread with each chunk (backpressure, see `PTYReader`).
/// - Input: `write` never blocks; pending input is capped (`PTYWriter`).
/// - End: `onExit` fires exactly once after a natural exit or `terminate()`; not after `deinit` (ADR 0018, see
///   `PTYSessionLifecycle`).
/// - Every PTY failure is logged (call name and `errno` only) and mapped to a localized `TerminalError`
///   (`PTYErrorMapping`).
final class PseudoTerminal: Sendable {
    /// Spawns the request on the slave of the given master; on failure it closes the master (as `PTYSpawner` does).
    /// A seam for tests (e.g. to see which thread the spawn runs on).
    typealias Launcher = @Sendable (PTYSpawnRequest, PTYWindowSize, PTYMasterDevice) throws(PTYError)
        -> PTYChildProcess

    static let defaultLauncher: Launcher = { request, windowSize, master throws(PTYError) in
        try PTYSpawner().launch(request, windowSize: windowSize, master: master)
    }

    let pid: pid_t
    let master: PTYMasterDevice
    let reader: PTYReader
    let writer: PTYWriter
    private let lifecycle: PTYSessionLifecycle
    private let request: PTYSpawnRequest
    private let logger: Logger
    #if KITE_TERMINAL_RECORDER
        /// The local recording of this session (recorder build only, brief T16); set once by `start`.
        private let recorderSession = OSAllocatedUnfairLock<TerminalRecorderSession?>(initialState: nil)
    #endif

    private init(lifecycle: PTYSessionLifecycle, parts: PseudoTerminalParts, request: PTYSpawnRequest, logger: Logger) {
        pid = lifecycle.pid
        master = parts.child.master
        reader = parts.reader
        writer = parts.writer
        self.lifecycle = lifecycle
        self.request = request
        self.logger = logger
    }

    /// Starts `request` on a new PTY of `windowSize`. The system calls run on a background queue.
    ///
    /// - Parameters:
    ///   - onOutput: called on the reader thread with each chunk; the next read waits until it returns. The buffer
    ///     is valid only during the call.
    ///   - onExit: called once, on a background thread, after a natural exit or `terminate()`.
    ///   - launcher: the spawn step; tests wrap the default.
    static func start(
        _ request: PTYSpawnRequest,
        windowSize: PTYWindowSize,
        reaper: ChildProcessReaper,
        logger: Logger,
        onOutput: @escaping @Sendable (UnsafeRawBufferPointer) -> Void,
        onExit: @escaping @Sendable (TerminalExitStatus) -> Void,
        launcher: @escaping Launcher = defaultLauncher
    ) async throws(TerminalError) -> PseudoTerminal {
        #if KITE_TERMINAL_RECORDER
            let recorder = TerminalRecorderSession.make(windowSize: windowSize, logger: logger)
            let onOutput = recorder?.recording(output: onOutput) ?? onOutput
            let onExit = recorder?.finishing(onExit: onExit) ?? onExit
        #endif
        let result = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: Result { () throws(PTYError) in
                    try PseudoTerminalParts.make(
                        request, windowSize: windowSize, reaper: reaper, logger: logger, onOutput: onOutput,
                        launcher: launcher
                    )
                })
            }
        }
        switch result {
        case let .success(parts):
            let lifecycle = PTYSessionLifecycle(
                child: parts.child, reader: parts.reader, writer: parts.writer, reaper: reaper, logger: logger,
                onExit: onExit
            )
            #if KITE_TERMINAL_RECORDER
                let terminal = PseudoTerminal(lifecycle: lifecycle, parts: parts, request: request, logger: logger)
                terminal.recorderSession.withLock { $0 = recorder }
                recorder?.attach(pid: terminal.pid)
                return terminal
            #else
                return PseudoTerminal(lifecycle: lifecycle, parts: parts, request: request, logger: logger)
            #endif
        case let .failure(error):
            #if KITE_TERMINAL_RECORDER
                recorder?.cancel()
            #endif
            throw mapped(error, request: request, logger: logger)
        }
    }

    deinit {
        #if KITE_TERMINAL_RECORDER
            recorderSession.withLock { $0 }?.finish()
        #endif
        lifecycle.abandon()
    }

    /// `false` once the child has exited or the session was terminated.
    var isRunning: Bool {
        lifecycle.isRunning
    }

    /// Sends input to the child; never blocks. Throws `.pendingInputLimitReached` when the input would exceed the cap
    /// (nothing of it is sent). After the session ended the input is dropped.
    func write(_ bytes: [UInt8]) throws(TerminalError) {
        try writer.send(bytes)
        #if KITE_TERMINAL_RECORDER
            recorderSession.withLock { $0 }?.record(input: bytes)
        #endif
    }

    /// Sets the window size on the master (`TIOCSWINSZ`, TE-PTY-06); the kernel sends SIGWINCH to the foreground
    /// group. Does nothing once the master is closed.
    func resize(_ size: PTYWindowSize) throws(TerminalError) {
        do {
            _ = try master.withOpenDescriptor { descriptor throws(PTYError) in
                try size.apply(to: descriptor)
            }
        } catch {
            throw Self.mapped(error, request: request, logger: logger)
        }
        #if KITE_TERMINAL_RECORDER
            recorderSession.withLock { $0 }?.record(resize: size)
        #endif
    }

    /// Ends the session without blocking (ADR 0018); `onExit` follows once. A second call does nothing.
    func terminate() {
        #if KITE_TERMINAL_RECORDER
            recorderSession.withLock { $0 }?.finish()
        #endif
        lifecycle.terminate()
    }

    /// `.idle` once the session ended; otherwise the inspector reads a close-on-exec duplicate of the master, taken
    /// under the lock that guards closing it (TE-PTY-11). The inspector owns and closes the duplicate.
    func foregroundActivity(using inspector: any ForegroundProcessInspecting) async -> TerminalForegroundActivity {
        guard let duplicate = runningMasterDuplicate() else {
            return .idle
        }
        return await inspector.activity(shellPID: pid, terminalDescriptor: duplicate)
    }

    /// The agent process of the foreground group (step 52), read like `foregroundActivity`; `nil` once ended.
    func agentProcess(using inspector: any ForegroundProcessInspecting) async -> AgentProcessIdentity? {
        guard let duplicate = runningMasterDuplicate() else {
            return nil
        }
        return await inspector.agentProcess(shellPID: pid, terminalDescriptor: duplicate)
    }

    /// Whether the foreground group runs a command outside it (UPDATEWAIT), read like `foregroundActivity`; `false`
    /// once ended.
    func runsDetachedCommand(using inspector: any ForegroundProcessInspecting) async -> Bool {
        guard let duplicate = runningMasterDuplicate() else {
            return false
        }
        return await inspector.runsDetachedCommand(shellPID: pid, terminalDescriptor: duplicate)
    }

    /// A close-on-exec duplicate of the master while the session runs (the caller's inspector owns it); `nil` once
    /// the session ended or when it cannot be taken (logged with its `errno`).
    private func runningMasterDuplicate() -> Int32? {
        guard lifecycle.isRunning else {
            return nil
        }
        do {
            return try master.duplicate()
        } catch {
            let code = Self.code(of: error)
            logger.error("Could not duplicate the terminal descriptor (errno \(code, privacy: .public))")
            return nil
        }
    }

    /// The shell's current folder (the inspector reads it off the caller's actor); `nil` once the session ended.
    func shellWorkingDirectory(using inspector: any ForegroundProcessInspecting) async -> URL? {
        guard lifecycle.isRunning else {
            return nil
        }
        return await inspector.workingDirectory(shellPID: pid)
    }

    /// Logs the PTY failure (call name and `errno` only; never paths, arguments or environment), then maps it.
    private static func mapped(_ error: PTYError, request: PTYSpawnRequest, logger: Logger) -> TerminalError {
        switch error {
        case let .callFailed(call, code):
            logger.error("PTY call \(call, privacy: .public) failed with errno \(code, privacy: .public)")
        case .embeddedNUL:
            logger.error("PTY spawn refused: an argument or the environment contains a NUL byte")
        }
        return PTYErrorMapping.terminalError(
            for: error,
            shell: request.executable,
            workingDirectory: request.workingDirectory
        )
    }

    private static func code(of error: PTYError) -> Int32 {
        if case let .callFailed(_, code) = error {
            return code
        }
        return EINVAL
    }
}
