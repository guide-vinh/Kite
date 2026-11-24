import CoreKit
import Foundation

/// Creates `SwiftTermSession`s with the default (denying) OSC 52 clipboard-write policy. Each gets its configuration's
/// `projectRoot` and `openFileInEditor` for ⌘-clicked project files (brief 49 P3). Each session's view reads
/// `inputBehavior` at each Shift-Return and each finished selection (so a change reaches running sessions too), and
/// keeps the scrollback length of `scrollback`.
@MainActor
public struct SwiftTermSessionProvider: TerminalSessionProvider {
    private let loggerFactory: LoggerFactory
    private let foregroundInspector: any ForegroundProcessInspecting
    private let inputBehavior: @MainActor () -> TerminalInputBehavior
    private let openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)?
    private let scrollback: TerminalScrollbackLength?
    private let program: TerminalProgramIdentity?

    /// - Parameters:
    ///   - openFileInEditor: opens a ⌘-clicked `file` link or `path:line[:col]` inside a session's project root in
    ///     the App's editor (brief 49 P3, as `KiteTerminalSessionProvider`); `nil`: revealed in Finder.
    ///   - scrollback: the Settings scrollback length every session follows, also while it runs; `nil`: SwiftTerm's
    ///     own default.
    ///   - program: `TERM_PROGRAM` and its version for every shell (step 50 A10); `nil` sets neither.
    public init(
        loggerFactory: LoggerFactory,
        foregroundInspector: any ForegroundProcessInspecting = LibprocForegroundProcessInspector(),
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)? = nil,
        inputBehavior: @escaping @MainActor () -> TerminalInputBehavior = { TerminalInputBehavior() },
        scrollback: TerminalScrollbackLength? = nil,
        program: TerminalProgramIdentity? = nil
    ) {
        self.loggerFactory = loggerFactory
        self.foregroundInspector = foregroundInspector
        self.openFileInEditor = openFileInEditor
        self.inputBehavior = inputBehavior
        self.scrollback = scrollback
        self.program = program
    }

    public func makeSession(configuration: TerminalConfiguration) -> any TerminalSession {
        let session = SwiftTermSession(
            configuration: configuration,
            logger: loggerFactory.logger(for: .terminalKit),
            locale: .current,
            foregroundInspector: foregroundInspector,
            openFileInEditor: openFileInEditor,
            program: program
        )
        session.terminalView.inputBehavior = inputBehavior
        if let scrollback {
            session.followScrollback(scrollback)
        }
        return session
    }
}
