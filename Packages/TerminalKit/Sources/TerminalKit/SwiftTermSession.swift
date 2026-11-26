import AppKit
import CoreKit
import Darwin
import Observation
import os
import SwiftTerm
import TerminalCore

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
    @ObservationIgnored public var onBell: (@MainActor () -> Void)?
    @ObservationIgnored public var onUserInput: (@MainActor () -> Void)?

    /// The SwiftTerm view (an `NSView`).
    public var view: AnyObject {
        terminalView
    }

    @ObservationIgnored let terminalView: KiteTerminalView
    /// Retained here because `terminalDelegate` and `processDelegate` are weak.
    @ObservationIgnored let delegateProxy: TerminalDelegateProxy
    @ObservationIgnored private let exitRelay: ProcessExitRelay
    @ObservationIgnored let configuration: TerminalConfiguration
    @ObservationIgnored let environment: [String]
    @ObservationIgnored private let reaper: ChildProcessReaper
    @ObservationIgnored let foregroundInspector: any ForegroundProcessInspecting
    @ObservationIgnored let logger: Logger
    @ObservationIgnored let startupCommandGate: TerminalStartupCommandGate
    /// Shell integration (brief 49 Peer 1): status and commands from the OSC 633 marks (`+ShellIntegration`).
    let shellIntegration: ShellIntegrationMonitor
    /// The prompts by `BufferLine` identity, with their command rows and exit status.
    @ObservationIgnored let promptLog = SwiftTermPromptLog()
    /// Marks decoded during SwiftTerm's feed, handled once the chunk is fed (never from inside SwiftTerm's parser).
    @ObservationIgnored var pendingShellMarks: [ShellIntegrationMark] = []
    /// OSC 9 / 777 signals, handed on after each chunk (`+AgentSignals`).
    @ObservationIgnored let agentSignals = TerminalAgentSignalRelay()
    /// Asks before a multi-line insert while bracketed paste is off, and tells about a paste over the cap
    /// (`insert(text:)`). A test seam (step 50 A13).
    @ObservationIgnored var pasteConfirmer: any TerminalPasteConfirming = AlertPasteConfirmer()
    @ObservationIgnored private(set) var state: SwiftTermSessionState = .idle
    /// The restored output to feed before the shell starts (`+Scrollback`); emptied once fed.
    @ObservationIgnored var restoredScrollbackBytes: [UInt8] = []
    /// PID of a spawned shell that nobody has reaped or taken over yet; read by the nonisolated `deinit`.
    /// Set by `start()`, cleared when the natural exit is handled or `terminate()` hands the PID to the reaper.
    @ObservationIgnored private let unreapedPID = OSAllocatedUnfairLock<pid_t?>(initialState: nil)

    /// The public convenience initializer is in `SwiftTermSession+Init`.
    ///
    /// - Parameters:
    ///   - linkWorkspace: where ⌘-clicked files are revealed (a seam: tests pass a fake).
    ///   - program: `TERM_PROGRAM` and its version for the shell (step 50 A10); `nil` sets neither.
    ///   - resizeClock: the resize throttle's clock (a seam: tests move it by hand).
    init(
        configuration: TerminalConfiguration,
        logger: Logger,
        locale: Locale,
        localeAvailability: POSIXLocaleAvailability,
        linkOpener: any TerminalLinkOpening,
        foregroundInspector: any ForegroundProcessInspecting,
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)?,
        linkWorkspace: any TerminalWorkspace,
        program: TerminalProgramIdentity? = nil,
        resizeClock: TerminalResizeClock = .live
    ) {
        self.configuration = configuration
        self.foregroundInspector = foregroundInspector
        self.logger = logger
        var generator = SystemRandomNumberGenerator()
        let plan = ShellIntegrationLaunch.plan(
            setup: configuration.shellIntegration, failure: configuration.shellIntegrationFailure,
            shell: configuration.shellEnvironment.shell, generator: &generator
        )
        shellIntegration = ShellIntegrationMonitor(status: plan.status, nonce: plan.launch?.nonce ?? "")
        environment = TerminalEnvironmentBuilder.entries(
            shellVariables: configuration.shellEnvironment.variables,
            overrides: configuration.environmentOverrides,
            locale: locale,
            localeAvailability: localeAvailability,
            shellIntegration: plan.launch,
            program: program
        )
        title = configuration.shellEnvironment.shell?.lastPathComponent
            ?? configuration.workingDirectory.lastPathComponent
        let view = Self.makeView(configuration: configuration, logger: logger)
        terminalView = view
        delegateProxy = TerminalDelegateProxy(
            target: view, linkOpener: linkOpener, logger: logger,
            fileLinkHandler: WorkspaceTerminalLinkHandler.forSession(
                projectRoot: configuration.projectRoot, workspace: linkWorkspace, logger: logger,
                openFileInEditor: openFileInEditor
            ),
            projectRoot: configuration.projectRoot?.path(percentEncoded: false),
            resizeClock: resizeClock
        )
        exitRelay = ProcessExitRelay()
        reaper = ChildProcessReaper(gracePeriod: TerminalKitTiming.terminationGracePeriod)
        startupCommandGate = TerminalStartupCommandGate(command: configuration.startupCommand)
        view.terminalDelegate = delegateProxy
        view.processDelegate = exitRelay
        wireCallbacks(of: view)
        wireCommandBlocks(of: view, integrated: plan.launch != nil) // Brief 49 P4.
        wireTransfer(of: view) // Step 50 W2, A8.
        restoredScrollbackBytes = TerminalRestoredScrollback.bytes(
            for: configuration.restoredScrollback, locale: locale
        )
    }

    /// Connects the view's and relay's callbacks; each holds the session weakly.
    private func wireCallbacks(of view: KiteTerminalView) {
        delegateProxy.onTitleChange = { [weak self] newTitle in
            self?.title = newTitle
        }
        delegateProxy.onBell = { [weak self] in
            self?.onBell?()
        }
        delegateProxy.onUserInput = { [weak self] in
            // The user's keys came first: a startup command typed after them would join them on one line.
            self?.startupCommandGate.cancel()
            self?.onUserInput?()
        }
        exitRelay.onProcessTerminated = { [weak self] rawStatus in
            self?.handleProcessTerminated(rawStatus: rawStatus)
        }
        view.onOutput = { [weak self] in
            self?.handlePendingShellMarks()
            self?.agentSignals.flush()
            self?.startupCommandGate.outputReceived()
        }
        registerShellIntegrationHandler(on: view)
        registerAgentSignalHandlers(on: view)
        wirePathLinks(of: view) // Brief 49 P3; step 50 X4b.
        startupCommandGate.onDeliver = { [weak self] bytes in
            self?.typeStartupCommand(bytes)
        }
    }

    /// Writes straight to the process, past the view's input path: this is not the user typing, so `onUserInput`
    /// (which the bell logic reads) must not fire. The text is never logged.
    private func typeStartupCommand(_ bytes: [UInt8]) {
        terminalView.process?.send(data: bytes[...])
        logger.debug("Typed the startup command")
    }

    /// The terminal view with the configured font and, when given, theme.
    private static func makeView(configuration: TerminalConfiguration, logger: Logger) -> KiteTerminalView {
        let view = KiteTerminalView(frame: .zero)
        view.font = TerminalFontResolver.font(
            name: configuration.fontName,
            size: configuration.fontSize,
            logger: logger
        )
        if let theme = configuration.theme {
            install(theme, on: view)
        } else {
            view.followsSystemColors = true // `KiteTerminalView+SystemColors`.
            view.applySystemColors()
        }
        view.apply(cursor: configuration.cursor)
        return view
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
        feedRestoredScrollback() // Above the first prompt (FR-TERM-25).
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
        let terminal = terminalView.getTerminal()
        delegateProxy.startCoalescingResizes(from: TerminalResizeGrid(columns: terminal.cols, rows: terminal.rows))
        unreapedPID.withLock { $0 = pid }
        enableUTF8Erase()
        startupCommandGate.shellStarted()
        logger.debug("Terminal session started, pid \(pid, privacy: .public)")
    }

    /// Sets `IUTF8` on the new PTY (`PTYTerminalSettings`). Not fatal: without it only a cooked-mode erase of a
    /// multi-byte letter is affected, so the failure is logged and the session goes on.
    private func enableUTF8Erase() {
        guard let master = terminalView.process?.childfd, master >= 0 else {
            return
        }
        do {
            try PTYTerminalSettings.enableUTF8Erase(on: master)
        } catch {
            logger.error("Could not set IUTF8 on the terminal: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Ends the shell without blocking: closes the PTY and sends SIGTERM (SwiftTerm), then reaps the process
    /// off the main thread, sending SIGKILL after `TerminalKitTiming.terminationGracePeriod`.
    public func terminate() {
        guard case let .running(pid) = state else {
            return
        }
        state = .terminating
        startupCommandGate.cancel()
        delegateProxy.closeResizes()
        unreapedPID.withLock { $0 = nil }
        terminalView.terminate()
        let reaper = reaper
        Task {
            let rawStatus = await reaper.reap(pid: pid)
            finish(with: WaitStatus.decode(rawStatus))
        }
    }

    /// Reads the shell pid and duplicates the pty master here, on the main actor (so a later `terminate()` cannot
    /// make the inspector read a reused descriptor number), then lets the inspector read and close the duplicate off
    /// the main actor. The duplicate is close-on-exec, so a shell spawned meanwhile never inherits it.
    public func foregroundActivity() async -> TerminalForegroundActivity {
        guard case let .running(pid) = state, let master = terminalView.process?.childfd, master >= 0 else {
            return .idle
        }
        let duplicate = fcntl(master, F_DUPFD_CLOEXEC, 0)
        guard duplicate >= 0 else {
            logger.error("Could not duplicate the terminal descriptor; treating the session as idle")
            return .idle
        }
        return await foregroundInspector.activity(shellPID: pid, terminalDescriptor: duplicate)
    }

    /// The shell pid is read here, on the main actor; the inspector reads its folder off the main actor.
    public func shellWorkingDirectory() async -> URL? {
        guard case let .running(pid) = state else {
            return nil
        }
        return await foregroundInspector.workingDirectory(shellPID: pid)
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
        handlePendingShellMarks()
        shellIntegration.shellEnded()
        state = .exited
        startupCommandGate.cancel()
        delegateProxy.closeResizes()
        unreapedPID.withLock { $0 = nil }
        exitStatus = status
        logger.debug("Terminal session ended")
        onExit?(status)
    }
}
