import Foundation

public extension TerminalError {
    /// The case's name without its payload, for logs (brief T18 fix round 1, SEC-05): the payloads hold a folder or
    /// shell name, which must never be logged (ADR 0031 D9), whatever the privacy level.
    var logLabel: String {
        switch self {
        case .noUsableShell: "noUsableShell"
        case .workingDirectoryMissing: "workingDirectoryMissing"
        case .startFailed: "startFailed"
        case .terminalDeviceUnavailable: "terminalDeviceUnavailable"
        case .pendingInputLimitReached: "pendingInputLimitReached"
        }
    }
}
