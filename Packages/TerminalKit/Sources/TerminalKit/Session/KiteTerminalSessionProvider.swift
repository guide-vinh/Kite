import AppKit
import CoreKit
import Foundation

/// Creates `KiteTerminalSession`s (Kite's own terminal, ADR 0031 D11). `options` is read for every new session, so a
/// Settings change applies to the next tab; running sessions keep theirs, except the scrollback length, which every
/// session follows while it runs when `scrollback` is given (brief KE-C item 3), and Option as Meta and scroll to
/// bottom on input, which every session reads at each key from `keyOptions` when it is given (AUDIT3 ST11).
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
    private let openImage: (@MainActor (TerminalImageRequest) -> Void)?
    private let linkWorkspace: any TerminalWorkspace
    private let program: TerminalProgramIdentity?
    private let scrollback: TerminalScrollbackLength?
    private let keyOptions: TerminalKeyOptions?
    private let pasteboardName: String?

    /// - Parameters:
    ///   - openFileInEditor: opens a ⌘-clicked `file://` link inside a session's project root in the App's editor;
    ///     `nil` (default): such files are revealed in Finder.
    ///   - program: `TERM_PROGRAM` and its version for every shell (step 50 A10); `nil` sets neither.
    ///   - scrollback: the Settings scrollback length every session follows, also while it runs; `nil`: each session
    ///     keeps the length `options` gave it when it started.
    ///   - openImage: shows a printed image path the user ⌘-clicked or picked in the context menu (G11), inside the
    ///     project or not; `nil`: an existing image is revealed in Finder.
    ///   - pasteboardName: the named pasteboard of every session's Copy and Paste; `nil`: the general pasteboard.
    ///   - keyOptions: the Settings Option as Meta and scroll to bottom on input every session reads at each key;
    ///     `nil`: each session keeps the values `options` gave it when it started.
    public init(
        loggerFactory: LoggerFactory,
        foregroundInspector: any ForegroundProcessInspecting = LibprocForegroundProcessInspector(),
        options: @escaping @MainActor () -> KiteTerminalOptions = { .default },
        inputBehavior: @escaping @MainActor () -> TerminalInputBehavior = { TerminalInputBehavior() },
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)? = nil,
        program: TerminalProgramIdentity? = nil,
        scrollback: TerminalScrollbackLength? = nil,
        openImage: (@MainActor (TerminalImageRequest) -> Void)? = nil,
        pasteboardName: String? = nil,
        keyOptions: TerminalKeyOptions? = nil
    ) {
        self.init(
            loggerFactory: loggerFactory, foregroundInspector: foregroundInspector, options: options,
            inputBehavior: inputBehavior, openFileInEditor: openFileInEditor, linkWorkspace: NSWorkspace.shared,
            program: program, scrollback: scrollback, openImage: openImage, pasteboardName: pasteboardName,
            keyOptions: keyOptions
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
        scrollback: TerminalScrollbackLength? = nil,
        openImage: (@MainActor (TerminalImageRequest) -> Void)? = nil,
        pasteboardName: String? = nil,
        keyOptions: TerminalKeyOptions? = nil
    ) {
        self.keyOptions = keyOptions
        self.pasteboardName = pasteboardName
        self.openImage = openImage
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
            pasteboard: pasteboardName.map { NSPasteboard(name: .init($0)) } ?? .general,
            program: program
        )
        session.gridView.inputBehavior = inputBehavior
        session.gridView.keyOptions = keyOptions
        if let openImage {
            session.routeImages(to: openImage)
        }
        if let scrollback {
            session.followScrollback(scrollback)
        }
        return session
    }
}
