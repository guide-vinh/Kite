import CoreKit
import Foundation

/// Maps an internal `PTYError` to the localized `TerminalError` the user sees (CLAUDE.md §6).
///
/// - A call that sets up the pseudo-terminal device (open, unlock, name, slave open, termios, size) →
///   `.terminalDeviceUnavailable`: the usual cause is the system's PTY limit, which the user can relieve.
/// - `chdir` in the child → `.workingDirectoryMissing(workingDirectory)`.
/// - Everything else (pipe, fork, session setup, `execve`, allocation, a NUL byte in an argument, …) →
///   `.startFailed(shell:)`.
///
/// Pure: logging the original error (call name and `errno` only) is the caller's job.
enum PTYErrorMapping {
    /// Call names (as `PTYError.callFailed` carries them) that set up the terminal device.
    static let terminalDeviceCalls: Set<String> = [
        "posix_openpt",
        "grantpt",
        "unlockpt",
        "ptsname_r",
        "open(slave)",
        "tcsetattr",
        "ioctl(TIOCSWINSZ)",
    ]
    /// Call names that mean the working directory could not be entered.
    static let workingDirectoryCalls: Set<String> = ["chdir"]

    static func terminalError(for error: PTYError, shell: URL, workingDirectory: URL) -> TerminalError {
        switch error {
        case let .callFailed(call, _) where terminalDeviceCalls.contains(call):
            .terminalDeviceUnavailable
        case let .callFailed(call, _) where workingDirectoryCalls.contains(call):
            .workingDirectoryMissing(workingDirectory)
        case .callFailed, .embeddedNUL:
            .startFailed(shell: shell)
        }
    }
}
