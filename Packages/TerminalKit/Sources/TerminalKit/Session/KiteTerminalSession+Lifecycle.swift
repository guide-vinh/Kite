import CoreKit
import Foundation
import TerminalCore

/// Start, spawn, terminate and exit of a `KiteTerminalSession` (TE-PTY-10, ADR 0018 semantics).
public extension KiteTerminalSession {
    /// Validates the shell and the working directory (throwing as `SwiftTermSession` does), then spawns the login
    /// shell in the background. A second call does nothing.
    func start() throws(TerminalError) {
        guard state == .idle else {
            return
        }
        guard let shell = configuration.shellEnvironment.shell else {
            throw .noUsableShell
        }
        try validateWorkingDirectory()
        feedRestoredScrollback() // Above the first prompt (FR-TERM-25).
        state = .starting
        let request = PTYSpawnRequest(
            executable: shell,
            arguments: [TerminalKitDefaults.loginShellArgv0Prefix + shell.lastPathComponent],
            environment: environment,
            workingDirectory: configuration.workingDirectory
        )
        spawn(request, windowSize: initialWindowSize())
    }

    /// Ends the shell without blocking; `onExit` follows once. Before the spawn returned, the request is remembered
    /// and carried out as soon as it does. Does nothing before `start()` or after the end.
    func terminate() {
        switch state {
        case .starting:
            terminateRequested = true
            startupCommandGate.cancel()
        case .running:
            state = .terminating
            startupCommandGate.cancel()
            resizeThrottle.close()
            terminal?.terminate()
        case .idle, .terminating, .exited:
            return
        }
    }
}

extension KiteTerminalSession {
    /// The view's grid when it has a frame, else `KiteTerminalDefaults` (80 × 24).
    func initialWindowSize() -> PTYWindowSize {
        guard !gridView.bounds.isEmpty else {
            return PTYWindowSize(
                rows: UInt16(KiteTerminalDefaults.rows), columns: UInt16(KiteTerminalDefaults.columns)
            )
        }
        let grid = engine.gridSize
        return PTYWindowSize(rows: UInt16(clamping: grid.rows), columns: UInt16(clamping: grid.columns))
    }

    /// Runs the PTY spawn off the main actor; the result comes back here. Every closure holds the session weakly.
    private func spawn(_ request: PTYSpawnRequest, windowSize: PTYWindowSize) {
        let pump = pump
        let seams = seams
        let logger = logger
        Task { [weak self] in
            do throws(TerminalError) {
                let terminal = try await PseudoTerminal.start(
                    request, windowSize: windowSize, reaper: seams.reaper, logger: logger,
                    onOutput: { chunk in pump.deliver(chunk) },
                    onExit: { [weak self] status in
                        Task { @MainActor [weak self] in self?.finish(with: status) }
                    },
                    launcher: seams.launcher
                )
                self?.didSpawn(terminal)
            } catch {
                self?.spawnFailed(error)
            }
        }
    }

    /// The spawn returned: attach the reply path, carry out a `terminate()` that came meanwhile, apply a grid the
    /// view computed meanwhile. If the shell already exited (its exit arrived first), only the PTY is kept.
    private func didSpawn(_ terminal: PseudoTerminal) {
        self.terminal = terminal
        pump.attach(terminal.writer)
        guard state == .starting else {
            return
        }
        if terminateRequested {
            state = .terminating
            terminal.terminate()
            return
        }
        state = .running
        startupCommandGate.shellStarted()
        logger.debug("Kite terminal session started, pid \(terminal.pid, privacy: .public)")
        let grid = engine.gridSize
        applyGridNow(columns: grid.columns, rows: grid.rows) // At once: the start is not part of a burst.
    }

    /// CoreKit cannot report an asynchronous spawn failure from `start()`: the localized message is written into
    /// the session's own screen and the session ends with `.unknown`, so the tab shows it exited. The message holds
    /// a folder or shell name, which may contain any control character: those (and bidi controls) are removed
    /// first, so the name can never act as a sequence (SEC-06); only our own line breaks are fed as controls.
    private func spawnFailed(_ error: TerminalError) {
        logger.error("Kite terminal could not start the shell")
        let lineBreak = KiteTerminalDefaults.messageLineBreak
        let message = OSCTitleSanitizer.removingControls(error.localizedDescription)
        engine.feed(Array((lineBreak + message + lineBreak).utf8))
        finish(with: .unknown)
    }

    private func validateWorkingDirectory() throws(TerminalError) {
        let directory = configuration.workingDirectory
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(
            atPath: directory.path(percentEncoded: false),
            isDirectory: &isDirectory
        )
        guard exists, isDirectory.boolValue else {
            throw .workingDirectoryMissing(directory)
        }
    }
}
