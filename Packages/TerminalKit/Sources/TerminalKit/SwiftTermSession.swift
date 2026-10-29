import AppKit
import CoreKit
import Darwin
import Observation
import os
import SwiftTerm

/// A terminal session backed by SwiftTerm's `LocalProcessTerminalView`, running the user's login shell.
///
/// `title` and `exitStatus` are observable. `onExit` fires exactly once on the main actor, whether the shell
/// exits by itself or through `terminate()`.
///
/// If the session is deallocated while its shell is still running, `deinit` sends SIGHUP and SIGTERM, then hands
/// the PID to `ChildProcessReaper` (SIGKILL after `TerminalKitTiming.terminationGracePeriod`, then `waitpid`) on a
/// background queue. `onExit` is not called then: the owner is gone.
@MainActor
@Observable
public final class SwiftTermSession: TerminalSession {
    public let id = UUID()
    public private(set) var title: String
    public private(set) var exitStatus: TerminalExitStatus?
    @ObservationIgnored public var onExit: (@MainActor (TerminalExitStatus) -> Void)?

    /// The SwiftTerm view (an `NSView`).
    public var view: AnyObject {
        terminalView
    }

    @ObservationIgnored let terminalView: LocalProcessTerminalView
    /// Retained here because `terminalDelegate` and `processDelegate` are weak.
    @ObservationIgnored let delegateProxy: TerminalDelegateProxy
    @ObservationIgnored private let exitRelay: ProcessExitRelay
    @ObservationIgnored private let configuration: TerminalConfiguration
    @ObservationIgnored private let environment: [String]
    @ObservationIgnored private let reaper: ChildProcessReaper
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private(set) var state: SwiftTermSessionState = .idle
    /// PID of a spawned shell that nobody has reaped or taken over yet; read by the nonisolated `deinit`.
    /// Set by `start()`, cleared when the natural exit is handled or `terminate()` hands the PID to the reaper.
    @ObservationIgnored private let unreapedPID = OSAllocatedUnfairLock<pid_t?>(initialState: nil)

    /// - Parameters:
    ///   - locale: used to derive `LANG` when the captured environment has none.
    ///   - clipboardWritePolicy: OSC 52 writes; `.deny` by default. OSC 52 reads are always refused.
    public init(
        configuration: TerminalConfiguration,
        logger: Logger,
        locale: Locale,
        clipboardWritePolicy: ClipboardWritePolicy = .deny,
        clipboardWriter: any ClipboardWriting = SystemClipboardWriter()
    ) {
        self.configuration = configuration
        self.logger = logger
        environment = TerminalEnvironmentBuilder.entries(
            shellVariables: configuration.shellEnvironment.variables,
            overrides: configuration.environmentOverrides,
            locale: locale
        )
        title = configuration.shellEnvironment.shell?.lastPathComponent
            ?? configuration.workingDirectory.lastPathComponent
        let view = LocalProcessTerminalView(frame: .zero)
        view.font = TerminalFontResolver.font(
            name: configuration.fontName,
            size: configuration.fontSize,
            logger: logger
        )
        terminalView = view
        delegateProxy = TerminalDelegateProxy(
            target: view,
            clipboardWritePolicy: clipboardWritePolicy,
            clipboardWriter: clipboardWriter,
            logger: logger
        )
        exitRelay = ProcessExitRelay()
        reaper = ChildProcessReaper(gracePeriod: TerminalKitTiming.terminationGracePeriod)
        view.terminalDelegate = delegateProxy
        view.processDelegate = exitRelay
        delegateProxy.onTitleChange = { [weak self] newTitle in
            self?.title = newTitle
        }
        exitRelay.onProcessTerminated = { [weak self] rawStatus in
            self?.handleProcessTerminated(rawStatus: rawStatus)
        }
    }

    /// Validates, then spawns the shell. A second call after a successful start is a no-op.
    public func start() throws(TerminalError) {
        guard state == .idle else {
            return
        }
        guard let shell = configuration.shellEnvironment.shell else {
            throw .noUsableShell
        }
        try validateWorkingDirectory()
        terminalView.startProcess(
            executable: shell.path(percentEncoded: false),
            args: [],
            environment: environment,
            execName: TerminalKitDefaults.loginShellArgv0Prefix + shell.lastPathComponent,
            currentDirectory: configuration.workingDirectory.path(percentEncoded: false)
        )
        if state == .exited {
            return // SwiftTerm delivered the exit synchronously while arming its monitor.
        }
        guard let pid = terminalView.process?.shellPid, pid > 0 else {
            logger.error("SwiftTerm could not spawn the shell process")
            throw .startFailed(shell: shell)
        }
        state = .running(pid: pid)
        unreapedPID.withLock { $0 = pid }
        logger.debug("Terminal session started, pid \(pid, privacy: .public)")
    }

    /// Ends the shell without blocking: closes the PTY and sends SIGTERM (SwiftTerm), then reaps the process
    /// off the main thread, sending SIGKILL after `TerminalKitTiming.terminationGracePeriod`.
    public func terminate() {
        guard case let .running(pid) = state else {
            return
        }
        state = .terminating
        unreapedPID.withLock { $0 = nil }
        terminalView.terminate()
        let reaper = reaper
        Task {
            let rawStatus = await reaper.reap(pid: pid)
            finish(with: WaitStatus.decode(rawStatus))
        }
    }

    /// The PID `deinit` would still have to end and reap (`nil` when there is nothing to clean up).
    var pidPendingCleanup: pid_t? {
        unreapedPID.withLock { $0 }
    }

    /// Runs nonisolated (no `isolated deinit` on macOS 14), so it touches only `Sendable` `let`s.
    /// After a natural exit SwiftTerm has already reaped the shell and `unreapedPID` is `nil`, so nothing is signalled.
    deinit {
        guard let pid = unreapedPID.withLock({ pid -> pid_t? in
            defer { pid = nil }
            return pid
        }) else {
            return
        }
        kill(pid, SIGHUP)
        kill(pid, SIGTERM)
        reaper.reapDetached(pid: pid)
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

    private func handleProcessTerminated(rawStatus: Int32?) {
        switch state {
        case .idle, .running:
            finish(with: WaitStatus.decode(rawStatus))
        case .terminating, .exited:
            return // The reaper reports the status after terminate(); never notify twice.
        }
    }

    private func finish(with status: TerminalExitStatus) {
        guard exitStatus == nil else {
            return
        }
        state = .exited
        unreapedPID.withLock { $0 = nil }
        exitStatus = status
        logger.debug("Terminal session ended")
        onExit?(status)
    }
}
