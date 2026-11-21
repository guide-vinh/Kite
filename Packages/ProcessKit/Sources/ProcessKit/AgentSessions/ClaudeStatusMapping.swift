import CoreKit

/// Claude Code's pid-file `status` and `waitingFor` as an `AgentSessionStatus` (step 52). Pure.
enum ClaudeStatusMapping {
    static let busy = "busy"
    static let idle = "idle"
    static let shell = "shell"
    static let waiting = "waiting"
    static let permissionPrompt = "permission prompt"
    static let inputNeeded = "input needed"
    static let dialogOpen = "dialog open"

    /// `busy` is working; `idle` and `shell` are idle; `waiting` maps its reason; anything else is unknown (`nil`).
    static func status(_ status: String?, waitingFor: String?) -> AgentSessionStatus? {
        switch status {
        case busy: .working
        case idle, shell: .idle
        case waiting: .waiting(reason(waitingFor))
        default: nil
        }
    }

    /// "permission prompt", "input needed" and "dialog open" by name; any other reason (or none) is `.other`.
    static func reason(_ waitingFor: String?) -> AgentWaitReason {
        switch waitingFor {
        case permissionPrompt: .permission
        case inputNeeded: .input
        case dialogOpen: .dialog
        default: .other
        }
    }

    /// An API error that ended the last turn shows as `.failed` while the session is idle (or its state unknown); a
    /// working or waiting session is retrying or has moved on.
    static func status(_ recorded: AgentSessionStatus?, transcriptFailed: Bool) -> AgentSessionStatus? {
        guard transcriptFailed else {
            return recorded
        }
        switch recorded {
        case .idle, nil: return .failed
        default: return recorded
        }
    }
}
