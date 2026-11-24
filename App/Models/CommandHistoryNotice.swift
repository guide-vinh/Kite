import CoreKit

/// Why the Command History card may not get new commands (FR-TERM-21), shown as a note over the list, or alone when
/// the project has none yet. The first that applies wins.
enum CommandHistoryNotice: Equatable, Sendable {
    /// Settings → General → Remember terminal commands is off; what is saved is still listed.
    case recordingOff
    /// Shell integration is off (Settings, or the active tab started without it).
    case integrationOff
    /// Shell integration is on but this app run could not install it (S2); the error's readable message.
    case integrationUnavailable(String)
    /// The active tab's shell is not zsh; its file name.
    case unsupportedShell(String)
    /// The active tab's shell has not shown an integrated prompt yet.
    case waiting

    /// The note for these settings, this run's install error and the active tab's status (`nil`: no tab).
    static func current(
        isRecordingOn: Bool,
        isIntegrationOn: Bool,
        installError: ShellIntegrationError? = nil,
        activeStatus: ShellIntegrationStatus?
    ) -> CommandHistoryNotice? {
        if !isRecordingOn {
            return .recordingOff
        }
        if !isIntegrationOn {
            return .integrationOff
        }
        if let installError {
            return .integrationUnavailable(installError.localizedDescription)
        }
        switch activeStatus {
        case .off:
            return .integrationOff
        case let .unavailable(error):
            return .integrationUnavailable(error.localizedDescription)
        case let .unsupportedShell(name):
            return .unsupportedShell(name)
        case .waiting:
            return .waiting
        case .active, nil:
            return nil
        }
    }
}
