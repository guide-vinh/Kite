import Foundation

/// Failures of the command history (FR-TERM-20). Messages name no path and no command.
public enum CommandHistoryError: Error, LocalizedError, Sendable, Equatable {
    /// The project's saved history exists but cannot be read (damaged, or from a newer Kite). It is kept as it is
    /// until the user clears it.
    case unreadable
    /// The history could not be saved.
    case cannotWrite
    /// The saved history could not be deleted.
    case cannotDelete

    /// Readable message (EN + VI).
    public var errorDescription: String? {
        switch self {
        case .unreadable:
            String(
                localized: "Kite could not read this project’s command history. Clear it to start a new one.",
                table: "TerminalErrors",
                bundle: .module
            )
        case .cannotWrite:
            String(localized: "Kite could not save the command history.", table: "TerminalErrors", bundle: .module)
        case .cannotDelete:
            String(localized: "Kite could not delete the command history.", table: "TerminalErrors", bundle: .module)
        }
    }
}
