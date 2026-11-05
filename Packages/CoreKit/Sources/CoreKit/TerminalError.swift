import Foundation

/// Failures of a terminal session: starting it (`TerminalSession.start()`), its terminal device, and sending input
/// to it.
public enum TerminalError: Error, LocalizedError, Sendable, Equatable {
    /// `ShellEnvironment.shell` is `nil`: no usable login shell was found.
    case noUsableShell
    /// The working directory does not exist or is not a directory.
    case workingDirectoryMissing(URL)
    /// The terminal backend could not spawn the shell process.
    case startFailed(shell: URL)
    /// No pseudo-terminal could be opened or set up (usually the system's limit of terminals is reached).
    case terminalDeviceUnavailable
    /// The program is not reading its input and the waiting input is at its limit; the new input was not sent.
    case pendingInputLimitReached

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
        case .terminalDeviceUnavailable:
            return String(
                localized: "No terminal device is available. Close some terminal tabs or other terminal apps and try again.",
                table: "TerminalErrors",
                bundle: .module
            )
        case .pendingInputLimitReached:
            return String(
                localized: "Too much input is waiting for the program in this terminal. The paste was not sent.",
                table: "TerminalErrors",
                bundle: .module
            )
        }
    }
}
