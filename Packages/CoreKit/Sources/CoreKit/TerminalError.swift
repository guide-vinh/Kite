import Foundation

/// Failures of `TerminalSession.start()`.
public enum TerminalError: Error, LocalizedError, Sendable, Equatable {
    /// `ShellEnvironment.shell` is `nil`: no usable login shell was found.
    case noUsableShell
    /// The working directory does not exist or is not a directory.
    case workingDirectoryMissing(URL)
    /// The terminal backend could not spawn the shell process.
    case startFailed(shell: URL)

    /// Readable message (EN + VI). Shows only the last path component, never full paths.
    public var errorDescription: String? {
        switch self {
        case .noUsableShell:
            return String(
                localized: "No usable shell was found. Check the login shell set for your user account.",
                table: "TerminalErrors",
                bundle: .module
            )
        case let .workingDirectoryMissing(url):
            let name = url.lastPathComponent
            return String(
                localized: "The folder “\(name)” does not exist or is not a folder.",
                table: "TerminalErrors",
                bundle: .module
            )
        case let .startFailed(shell):
            let name = shell.lastPathComponent
            return String(
                localized: "Could not start the shell “\(name)”.",
                table: "TerminalErrors",
                bundle: .module
            )
        }
    }
}
