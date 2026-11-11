import CoreKit

/// Why the Command History card may not get new commands (FR-TERM-21), shown as a note over the list, or alone when
/// the project has none yet. The first that applies wins.
enum CommandHistoryNotice: Equatable, Sendable {
    /// Settings → General → Remember terminal commands is off; what is saved is still listed.
    case recordingOff
    /// Shell integration is off (Settings, or the active tab started without it).
    case integrationOff
    /// The active tab's shell is not zsh; its file name.
    case unsupportedShell(String)
    /// The active tab's shell has not shown an integrated prompt yet.
    case waiting

    /// The note for these settings and the active tab's status (`nil`: no tab).
    static func current(
        isRecordingOn: Bool,
        isIntegrationOn: Bool,
        activeStatus: ShellIntegrationStatus?
    ) -> CommandHistoryNotice? {
        if !isRecordingOn {
            return .recordingOff
        }
        if !isIntegrationOn {
            return .integrationOff
        }
        switch activeStatus {
        case .off:
            return .integrationOff
        case let .unsupportedShell(name):
            return .unsupportedShell(name)
        case .waiting:
            return .waiting
        case .active, nil:
            return nil
        }
    }
}
