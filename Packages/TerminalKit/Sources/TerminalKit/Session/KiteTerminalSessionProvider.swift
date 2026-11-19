import AppKit
import CoreKit
import Foundation

/// Creates `KiteTerminalSession`s (Kite's own terminal, ADR 0031 D11). `options` is read for every new session, so a
/// Settings change applies to the next tab; running sessions keep theirs, except the scrollback length, which every
/// session follows while it runs when `scrollback` is given (brief KE-C item 3, as `SwiftTermSessionProvider`).
/// Each session gets its configuration's `projectRoot` and `openFileInEditor` for ⌘-clicked project files (brief
/// T12w B2), and `inputBehavior`, which its view reads at each Shift-Return and each finished selection (so a change
/// reaches running sessions too).
@MainActor
public struct KiteTerminalSessionProvider: TerminalSessionProvider {
    private let loggerFactory: LoggerFactory
    private let foregroundInspector: any ForegroundProcessInspecting
    private let options: @MainActor () -> KiteTerminalOptions
    private let inputBehavior: @MainActor () -> TerminalInputBehavior
    private let openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)?
    private let linkWorkspace: any TerminalWorkspace
    private let program: TerminalProgramIdentity?
    private let scrollback: TerminalScrollbackLength?

    /// - Parameters:
    ///   - openFileInEditor: opens a ⌘-clicked `file://` link inside a session's project root in the App's editor;
    ///     `nil` (default): such files are revealed in Finder.
    ///   - program: `TERM_PROGRAM` and its version for every shell (step 50 A10); `nil` sets neither.
    ///   - scrollback: the Settings scrollback length every session follows, also while it runs; `nil`: each session
    ///     keeps the length `options` gave it when it started.
    public init(
        loggerFactory: LoggerFactory,
        foregroundInspector: any ForegroundProcessInspecting = LibprocForegroundProcessInspector(),
        options: @escaping @MainActor () -> KiteTerminalOptions = { .default },
        inputBehavior: @escaping @MainActor () -> TerminalInputBehavior = { TerminalInputBehavior() },
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)? = nil,
        program: TerminalProgramIdentity? = nil,
        scrollback: TerminalScrollbackLength? = nil
    ) {
        self.init(
            loggerFactory: loggerFactory, foregroundInspector: foregroundInspector, options: options,
            inputBehavior: inputBehavior, openFileInEditor: openFileInEditor, linkWorkspace: NSWorkspace.shared,
            program: program, scrollback: scrollback
        )
    }

    /// - Parameter linkWorkspace: where web links open and files are revealed (a seam: tests pass a fake).
    init(
        loggerFactory: LoggerFactory,
        foregroundInspector: any ForegroundProcessInspecting,
        options: @escaping @MainActor () -> KiteTerminalOptions,
        inputBehavior: @escaping @MainActor () -> TerminalInputBehavior = { TerminalInputBehavior() },
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)?,
        linkWorkspace: any TerminalWorkspace,
        program: TerminalProgramIdentity? = nil,
        scrollback: TerminalScrollbackLength? = nil
    ) {
        self.loggerFactory = loggerFactory
        self.foregroundInspector = foregroundInspector
        self.options = options
        self.inputBehavior = inputBehavior
        self.openFileInEditor = openFileInEditor
        self.linkWorkspace = linkWorkspace
        self.program = program
        self.scrollback = scrollback
    }

    public func makeSession(configuration: TerminalConfiguration) -> any TerminalSession {
        let session = KiteTerminalSession(
            configuration: configuration,
            options: options(),
            logger: loggerFactory.logger(for: .terminalKit),
            locale: .current,
            foregroundInspector: foregroundInspector,
            seams: KiteTerminalSeams(),
            openFileInEditor: openFileInEditor,
            linkWorkspace: linkWorkspace,
            program: program
        )
        session.gridView.inputBehavior = inputBehavior
        if let scrollback {
            session.followScrollback(scrollback)
        }
        return session
    }
}
