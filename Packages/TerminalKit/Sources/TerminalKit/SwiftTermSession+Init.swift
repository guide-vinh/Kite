import AppKit
import CoreKit
import os

public extension SwiftTermSession {
    /// - Parameters:
    ///   - locale: used to derive `LANG` when the captured environment has none.
    ///   - localeAvailability: whether macOS has the locale `LANG` would name.
    ///   - linkOpener: opens a link the user ⌘-clicked, once `TerminalLinkPolicy` allows it (`http` / `https` only).
    ///     OSC 52 clipboard reads and writes are always refused; there is no opt-in.
    ///   - foregroundInspector: reads the pty's foreground process group for `foregroundActivity()`.
    ///   - openFileInEditor: opens a ⌘-clicked `file` link or `path:line[:col]` inside `configuration.projectRoot` in
    ///     the App's editor, as on the Kite engine (brief 49 P3). `nil`, or no project root: revealed in Finder.
    ///   - program: `TERM_PROGRAM` and its version for the shell (step 50 A10); `nil` sets neither.
    convenience init(
        configuration: TerminalConfiguration,
        logger: Logger,
        locale: Locale,
        localeAvailability: POSIXLocaleAvailability = .live(),
        linkOpener: any TerminalLinkOpening = WorkspaceLinkOpener(),
        foregroundInspector: any ForegroundProcessInspecting = LibprocForegroundProcessInspector(),
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)? = nil,
        program: TerminalProgramIdentity? = nil
    ) {
        self.init(
            configuration: configuration, logger: logger, locale: locale, localeAvailability: localeAvailability,
            linkOpener: linkOpener, foregroundInspector: foregroundInspector, openFileInEditor: openFileInEditor,
            linkWorkspace: NSWorkspace.shared, program: program
        )
    }
}
