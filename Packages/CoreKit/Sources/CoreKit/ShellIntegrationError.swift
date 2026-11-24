import Foundation

/// Failures of installing the shell integration scripts at launch (FR-TERM-19). Terminals still start, without shell
/// integration for that app run.
public enum ShellIntegrationError: Error, LocalizedError, Sendable, Equatable {
    /// A script that ships with Kite could not be read from the app; its file name.
    case scriptUnavailable(String)
    /// The wrapper folder or one of its files could not be created or written.
    case cannotWrite(folder: URL)

    /// Readable message (EN + VI). Shows only the last path component, never full paths.
    public var errorDescription: String? {
        switch self {
        case let .scriptUnavailable(name):
            return String(
                localized: "Kite could not read the shell integration script “\(name)”.",
                table: "TerminalErrors",
                bundle: .module
            )
        case let .cannotWrite(folder):
            let name = folder.lastPathComponent
            return String(
                localized: "Kite could not write the shell integration files in “\(name)”.",
                table: "TerminalErrors",
                bundle: .module
            )
        }
    }
}
