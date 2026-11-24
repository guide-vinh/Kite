import CoreKit
import Foundation

/// Why a terminal tab has no running shell to show.
public enum TerminalPanelError: Error, LocalizedError, Equatable {
    /// The session could not be started (includes `.noUsableShell` when no login shell exists).
    case start(TerminalError)
    /// The session's view is not an `NSView`, so it cannot be shown.
    case unsupportedView

    /// The readable reason, from the start error or the package's strings.
    public var errorDescription: String? {
        switch self {
        case let .start(terminalError):
            terminalError.errorDescription
        case .unsupportedView:
            String(localized: "terminal.error.unsupportedView", table: "TerminalUI", bundle: .module)
        }
    }
}
