import CoreKit

/// What a `TerminalSurfaceView`'s chrome is given to draw: the terminal itself and the surface's state.
public struct TerminalSurfaceContent {
    /// The terminal view; the chrome places it (and pads it) as it likes.
    public let terminal: TerminalHostView
    /// Why there is no running shell; the chrome shows it in place of `terminal`.
    public let error: TerminalPanelError?
    /// How the shell ended; `nil` while it runs.
    public let exitStatus: TerminalExitStatus?

    /// `error`'s readable message.
    public var errorMessage: String? {
        error?.errorDescription
    }

    /// The sentence for `exitStatus` (`TerminalExitText`).
    public var exitMessage: String? {
        exitStatus.map(TerminalExitText.message(for:))
    }
}
