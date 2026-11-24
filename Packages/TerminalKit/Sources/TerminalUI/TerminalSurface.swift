import AppKit
import CoreKit
import Foundation
import Observation
import os

/// One terminal: makes its session, shows its view, starts, fails, exits, restarts and ends it.
///
/// **Callback order** of each new session (hosts that chain the session's callbacks rely on it):
/// 1. the session is made from `host.sessionConfiguration(...)` and its view checked (`NSView`, else
///    `.unsupportedView`);
/// 2. the surface sets the session's `onExit` (which records `exitStatus`), before anything else;
/// 3. `prepareSession` runs: the host sets or chains the session's callbacks (keep the previous one and call it first);
/// 4. the session becomes `session` and its view `hostedView`; `error` and `exitStatus` are cleared;
/// 5. `onSessionAttached` runs;
/// 6. the session is started; a failure shows `error` (and `onFailure` runs).
@MainActor
@Observable
public final class TerminalSurface {
    /// What the surface was created with.
    public let configuration: TerminalEmbedConfiguration
    /// The current session; `nil` before the first start and after a failed one. The escape hatch to the CoreKit
    /// protocol for what `perform(_:)` does not cover.
    public private(set) var session: (any TerminalSession)?
    /// The session's view (owned by the session); `nil` without a session.
    public private(set) var hostedView: NSView?
    /// Why there is no running shell; shown in place of the terminal.
    public private(set) var error: TerminalPanelError?
    /// How the current session's shell ended; `nil` while it runs.
    public private(set) var exitStatus: TerminalExitStatus?

    /// Runs for each new session after the surface set its `onExit` and before the session is shown and started
    /// (step 3 of the callback order).
    @ObservationIgnored public var prepareSession: (@MainActor (any TerminalSession) -> Void)?
    /// Runs once a new session is shown, before it starts, with the environment it runs with (step 5).
    @ObservationIgnored public var onSessionAttached: (@MainActor (any TerminalSession, ShellEnvironment) -> Void)?
    /// Runs after the surface showed `error` (no shell, a view that is not an `NSView`, or a failed start).
    @ObservationIgnored public var onFailure: (@MainActor (TerminalPanelError) -> Void)?

    @ObservationIgnored private let host: any TerminalEmbedHost
    @ObservationIgnored private let sessionProvider: any TerminalSessionProvider
    @ObservationIgnored private let logger: Logger
    /// The appearance the current session has (from its configuration, then `apply(_:)`).
    @ObservationIgnored var sessionAppearance: TerminalAppearance?
    @ObservationIgnored private var pendingStart: Task<Void, Never>?

    /// A surface on the package default provider: `configuration.engine`, its options and program, links to `host`.
    public convenience init(configuration: TerminalEmbedConfiguration, host: any TerminalEmbedHost) {
        self.init(
            configuration: configuration, host: host,
            sessionProvider: TerminalSurfaceDefaultProvider.make(configuration: configuration, host: host)
        )
    }

    /// A surface whose sessions come from `sessionProvider` (`configuration.engine`, `options` and `program` are then
    /// the provider's business).
    /// - Parameter logger: where the surface logs; `nil`: `configuration.loggerSubsystem`, category `TerminalUI`.
    public init(
        configuration: TerminalEmbedConfiguration,
        host: any TerminalEmbedHost,
        sessionProvider: any TerminalSessionProvider,
        logger: Logger? = nil
    ) {
        self.configuration = configuration
        self.host = host
        self.sessionProvider = sessionProvider
        self.logger = logger ?? Logger(subsystem: configuration.loggerSubsystem, category: Self.logCategory)
    }

    /// The session's title (it follows the program's), or a default name without a session.
    public var title: String {
        session?.title ?? String(localized: "terminal.surface.defaultTitle", table: "TerminalUI", bundle: .module)
    }

    /// Waits for `host.shellEnvironment()`, then starts a session (`start(in:)`). Replaces a start still waiting.
    public func start() {
        pendingStart?.cancel()
        pendingStart = Task { [weak self] in
            guard let host = self?.host, let environment = await host.shellEnvironment(), !Task.isCancelled else {
                return
            }
            self?.start(in: environment)
        }
    }

    /// Starts a session at once with `environment`, replacing what the surface shows (the caller ends a running
    /// session first). `launch` is read only once a shell exists.
    public func start(in environment: ShellEnvironment, launch: @autoclosure () -> TerminalSurfaceLaunch = .init()) {
        guard environment.shell != nil else {
            logger.error("No usable login shell; the terminal tab shows an error")
            fail(with: .start(.noUsableShell))
            return
        }
        let configuration = host.sessionConfiguration(
            environment: environment, embed: configuration, launch: launch()
        )
        let session = sessionProvider.makeSession(configuration: configuration)
        guard let view = session.view as? NSView else {
            logger.error("Terminal session view is not an NSView; not starting it")
            fail(with: .unsupportedView)
            return
        }
        let sessionID = session.id
        session.onExit = { [weak self] status in
            self?.sessionDidExit(sessionID: sessionID, status: status)
        }
        prepareSession?(session)
        attach(session, view: view, appearance: Self.appearance(of: configuration))
        onSessionAttached?(session, environment)
        do {
            try session.start()
        } catch {
            // Only the error's case, never its text: that can hold a folder or shell name (SEC-05).
            logger.error("Terminal session failed to start: \(error.logLabel, privacy: .public)")
            fail(with: .start(error))
        }
    }

    /// Ends the running shell and starts a new session with `host.shellEnvironment()` and the empty launch.
    public func restart() {
        terminate()
        start()
    }

    /// Ends the running shell and starts a new session at once with `environment` and the empty launch.
    public func restart(in environment: ShellEnvironment) {
        terminate()
        start(in: environment)
    }

    /// Ends the running shell (its exit is still recorded) and drops a start still waiting for the environment.
    public func terminate() {
        pendingStart?.cancel()
        pendingStart = nil
        session?.terminate()
    }

    // MARK: Private

    private static let logCategory = "TerminalUI"

    private static func appearance(of configuration: TerminalConfiguration) -> TerminalAppearance {
        TerminalAppearance(
            fontName: configuration.fontName, fontSize: configuration.fontSize, theme: configuration.theme,
            cursor: configuration.cursor
        )
    }

    private func attach(_ session: any TerminalSession, view: NSView, appearance: TerminalAppearance) {
        self.session = session
        hostedView = view
        error = nil
        exitStatus = nil
        sessionAppearance = appearance
    }

    private func fail(with error: TerminalPanelError) {
        session = nil
        hostedView = nil
        exitStatus = nil
        self.error = error
        sessionAppearance = nil
        onFailure?(error)
    }

    /// Records the exit of the session with `sessionID`; ignored for a session the surface no longer shows.
    private func sessionDidExit(sessionID: UUID, status: TerminalExitStatus) {
        guard session?.id == sessionID else {
            return
        }
        exitStatus = status
    }
}
