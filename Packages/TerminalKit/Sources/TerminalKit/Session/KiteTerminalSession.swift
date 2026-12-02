import AppKit
import CoreKit
import Foundation
import Observation
import os
import TerminalCore

/// A terminal session on Kite's own terminal: `PseudoTerminal` → `TerminalEngine` → `TerminalGridView`
/// (ADR 0031 D2/D6/D11, T10). Conforms to the unchanged CoreKit `TerminalSession`.
///
/// - `start()` validates synchronously, then spawns the login shell in the background. If that spawn fails, the
///   localized error is written into the session's own screen and the session ends with `.unknown`.
/// - `onExit` fires exactly once on the main actor, for a natural exit and after `terminate()` (ADR 0018).
/// - When the session is released while its shell runs, the `PseudoTerminal` it held ends and reaps the shell
///   (`PTYSessionLifecycle.abandon`); `onExit` is not called then: the owner is gone.
@MainActor
@Observable
public final class KiteTerminalSession: TerminalSession {
    public let id = UUID()
    public private(set) var title: String
    public private(set) var exitStatus: TerminalExitStatus?
    /// The shell's working directory from OSC 7 (`nil` until reported). Not part of the CoreKit protocol.
    public private(set) var currentDirectory: URL?
    @ObservationIgnored public var onExit: (@MainActor (TerminalExitStatus) -> Void)?
    @ObservationIgnored public var onBell: (@MainActor () -> Void)?
    @ObservationIgnored public var onUserInput: (@MainActor () -> Void)?
    /// OSC 9 / 777 signals from the payloads the engine queues, handed on after each wake (`applyHostChanges`).
    @ObservationIgnored let agentSignals = TerminalAgentSignalRelay()
    public var onAgentSignal: (@MainActor (TerminalAgentSignal) -> Void)? {
        get { agentSignals.onSignal }
        set { agentSignals.onSignal = newValue }
    }

    /// The `TerminalGridView` (an `NSView`).
    public var view: AnyObject {
        gridView
    }

    @ObservationIgnored let gridView: TerminalGridView
    @ObservationIgnored let engine: TerminalEngine
    @ObservationIgnored let pump: KiteOutputPump
    @ObservationIgnored let configuration: TerminalConfiguration
    @ObservationIgnored let environment: [String: String]
    @ObservationIgnored let foregroundInspector: any ForegroundProcessInspecting
    @ObservationIgnored let logger: Logger
    @ObservationIgnored let seams: KiteTerminalSeams
    /// The shell's name (or the folder's when there is no shell): the title until a program sets one.
    @ObservationIgnored let defaultTitle: String
    @ObservationIgnored let startupCommandGate: TerminalStartupCommandGate
    /// Folds a burst of grid changes into a few `TIOCSWINSZ` (A4); the engine itself reflows at once.
    @ObservationIgnored let resizeThrottle: TerminalResizeThrottle
    /// A zoom is being applied: its grid change is sent at once (`apply(fontName:size:)`).
    @ObservationIgnored var resizesAtOnce = false
    /// Shell integration (brief 49 Peer 1): status, commands from the OSC 633 payloads the engine queues.
    let shellIntegration: ShellIntegrationMonitor
    /// Observable so that a waiter can follow the start (`.starting` → `.running`) without polling.
    var state: KiteTerminalSessionState = .idle
    /// The running PTY once the spawn returned; kept after the exit (it no longer runs anything then).
    @ObservationIgnored var terminal: PseudoTerminal?
    /// `terminate()` came while the spawn was still running.
    @ObservationIgnored var terminateRequested = false
    /// The theme applied last; `nil` → the system colours, re-resolved when the appearance changes.
    @ObservationIgnored var theme: TerminalTheme?
    /// The restored output to feed before the shell starts (`+Scrollback`); emptied once fed.
    @ObservationIgnored var restoredScrollbackBytes: [UInt8]
    /// G7: the newest armed agent turn; the tasks of an older one do nothing (`+AgentTurns`).
    @ObservationIgnored var agentTurnGeneration = 0

    /// - Parameters:
    ///   - options: Option-as-Meta, scrollback length and scroll-to-bottom-on-input, read once here.
    ///   - locale: used to derive `LANG` when the captured environment has none.
    ///   - localeAvailability: whether macOS has the locale `LANG` would name.
    ///   - foregroundInspector: reads the PTY's foreground process group for `foregroundActivity()`.
    ///   - openFileInEditor: opens a ⌘-clicked `file://` link or `path:line[:col]` inside `configuration.projectRoot`
    ///     in the App's editor. `nil`, or no project root: such files are revealed in Finder.
    public convenience init(
        configuration: TerminalConfiguration,
        options: KiteTerminalOptions,
        logger: Logger,
        locale: Locale,
        localeAvailability: POSIXLocaleAvailability = .live(),
        foregroundInspector: any ForegroundProcessInspecting = LibprocForegroundProcessInspector(),
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)? = nil,
        program: TerminalProgramIdentity? = nil
    ) {
        self.init(
            configuration: configuration, options: options, logger: logger, locale: locale,
            localeAvailability: localeAvailability,
            foregroundInspector: foregroundInspector, seams: KiteTerminalSeams(), openFileInEditor: openFileInEditor,
            program: program
        )
    }

    /// - Parameters:
    ///   - linkWorkspace: where web links open and files are revealed (a seam: tests pass a fake).
    ///   - pasteboard: the grid view's pasteboard for Copy and Paste (a seam: tests pass a private named one).
    ///   - program: `TERM_PROGRAM` and its version for the shell (step 50 A10); `nil` sets neither.
    init(
        configuration: TerminalConfiguration,
        options: KiteTerminalOptions,
        logger: Logger,
        locale: Locale,
        localeAvailability: POSIXLocaleAvailability = .live(),
        foregroundInspector: any ForegroundProcessInspecting,
        seams: KiteTerminalSeams,
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)? = nil,
        linkWorkspace: any TerminalWorkspace = NSWorkspace.shared,
        pasteboard: NSPasteboard = .general,
        program: TerminalProgramIdentity? = nil
    ) {
        self.configuration = configuration
        self.foregroundInspector = foregroundInspector
        self.logger = logger
        self.seams = seams
        resizeThrottle = TerminalResizeThrottle(clock: seams.resizeClock)
        var generator = SystemRandomNumberGenerator()
        let plan = ShellIntegrationLaunch.plan(
            setup: configuration.shellIntegration, failure: configuration.shellIntegrationFailure,
            shell: configuration.shellEnvironment.shell, generator: &generator
        )
        shellIntegration = ShellIntegrationMonitor(status: plan.status, nonce: plan.launch?.nonce ?? "")
        environment = TerminalEnvironmentBuilder.variables(
            shellVariables: configuration.shellEnvironment.variables,
            overrides: configuration.environmentOverrides,
            locale: locale,
            localeAvailability: localeAvailability,
            shellIntegration: plan.launch,
            program: program
        )
        defaultTitle = configuration.shellEnvironment.shell?.lastPathComponent
            ?? configuration.workingDirectory.lastPathComponent
        title = defaultTitle
        theme = configuration.theme
        restoredScrollbackBytes = TerminalRestoredScrollback.bytes(
            for: configuration.restoredScrollback, locale: locale
        )
        startupCommandGate = TerminalStartupCommandGate(command: configuration.startupCommand)
        engine = Self.makeEngine(
            options: options, cursor: configuration.cursor, shellIntegrationNonce: plan.launch?.nonce ?? ""
        )
        pump = KiteOutputPump(engine: engine, logger: logger)
        let linkHandler = WorkspaceTerminalLinkHandler.forSession(
            projectRoot: configuration.projectRoot, workspace: linkWorkspace, logger: logger,
            openFileInEditor: openFileInEditor
        )
        gridView = Self.makeView(
            engine: engine, configuration: configuration, options: options, logger: logger, seams: seams,
            linkHandler: linkHandler, pasteboard: pasteboard
        )
        engine.setReportColors(gridView.renderer.colors.reportColors)
        wireView()
        // Brief 49 P3: a `path:line[:col]` without an OSC 7 folder resolves against the shell process's folder.
        gridView.shellFolder = { [weak self] in await self?.shellWorkingDirectory() }
        gridView.tracksPromptMarks = plan.launch != nil // Brief 49 P4: failure marks only with shell integration.
    }

    /// The nonce signs the `C` and `D` marks the screen puts on rows (brief 49 fix round 2, N1).
    private static func makeEngine(
        options: KiteTerminalOptions, cursor: TerminalCursorSetting, shellIntegrationNonce: String
    ) -> TerminalEngine {
        let range = KiteTerminalOptions.scrollbackLineRange
        return TerminalEngine(
            columns: KiteTerminalDefaults.columns,
            rows: KiteTerminalDefaults.rows,
            scrollbackLines: min(max(options.scrollbackLines, range.lowerBound), range.upperBound),
            configuration: TerminalEmulatorConfiguration(
                localHostNames: KiteLocalHostNames.current(),
                defaultCursorStyle: TerminalCursorStyleMapping.screenStyle(cursor),
                shellIntegrationNonce: shellIntegrationNonce
            )
        )
    }

    private static func makeView(
        engine: TerminalEngine,
        configuration: TerminalConfiguration,
        options: KiteTerminalOptions,
        logger: Logger,
        seams: KiteTerminalSeams,
        linkHandler: any TerminalLinkHandling,
        pasteboard: NSPasteboard
    ) -> TerminalGridView {
        let colors = configuration.theme.map(TerminalRenderColors.init(theme:))
            ?? KiteSystemTerminalColors.renderColors(for: NSAppearance.currentDrawing())
        let view = TerminalGridView(
            engine: engine, fontName: configuration.fontName, fontSize: configuration.fontSize, colors: colors,
            logger: logger, reduceMotion: seams.reduceMotion, pasteboard: pasteboard, linkHandler: linkHandler,
            wakeScheduler: seams.wakeScheduler
        )
        view.optionAsMeta = options.optionAsMeta.coreValue
        view.scrollsToBottomOnInput = options.scrollsToBottomOnInput
        view.projectRoot = configuration.projectRoot?.path(percentEncoded: false)
        view.findBarColors = configuration.theme?.findBar
        return view
    }

    /// Ends the session once: records the status and calls `onExit`. Later calls do nothing. Marks the engine still
    /// holds are handled first, so a command that finished just before the exit is reported with its status.
    func finish(with status: TerminalExitStatus) {
        guard exitStatus == nil else {
            return
        }
        applyHostChanges()
        shellIntegration.shellEnded()
        state = .exited
        startupCommandGate.cancel()
        resizeThrottle.close()
        exitStatus = status
        logger.debug("Kite terminal session ended")
        onExit?(status)
    }

    /// After each wake: the title (OSC 0/2, sanitized; a cleared title goes back to the shell's name), the OSC 7
    /// directory, the OSC 9 / 777 agent signals, and the bell (any number of BEL since the last wake is one `onBell`;
    /// the App applies the rate limit
    /// and shows it). An OSC 52 clipboard write is never applied (the emulator's policy is deny, as with SwiftTerm).
    func applyHostChanges() {
        let changes = engine.takeHostChanges()
        if let newTitle = changes.title {
            let sanitized = TerminalTitleSanitizer.sanitize(newTitle)
            title = sanitized.isEmpty ? defaultTitle : sanitized
        } else if changes.titleCleared {
            title = defaultTitle
        }
        if changes.workingDirectoryChanged, let path = engine.workingDirectory {
            currentDirectory = URL(filePath: path, directoryHint: .isDirectory)
        }
        if changes.bellCount > 0 {
            onBell?()
        }
        for payload in changes.shellIntegrationPayloads {
            shellIntegration.receive(payload[...])
        }
        for payload in changes.agentPayloads {
            agentSignals.receive(number: payload.number, payload: payload.bytes[...])
        }
        agentSignals.flush() // Once per wake: the signals, then `.output`.
    }
}
