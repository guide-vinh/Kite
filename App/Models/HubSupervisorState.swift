import Foundation

/// A project Supervisor's state on the Coordinator dashboard (HUBV2), merged from its `STATUS.md` and its live tab
/// (`state(status:live:)`, the approved order): STATUS `blocked` → Blocked; STATUS waiting for the user, or the live
/// tab needs the user → Needs you; the live tab works → Working; no live tab → Not open; else Idle.
enum HubSupervisorState: Sendable, Equatable {
    case working(progress: Int?)
    case needsYou
    case idle
    case blocked
    case notOpen

    static func state(status: HubStatusState?, live: MenuBarSessionState?) -> HubSupervisorState {
        if status == .blocked {
            return .blocked
        }
        if status == .waitingForUser || live?.needsUser == true {
            return .needsYou
        }
        guard let live else {
            return .notOpen
        }
        if case let .working(progress) = live {
            return .working(progress: progress)
        }
        return .idle
    }

    /// The counters of the dashboard's summary line, in its order.
    enum Kind: CaseIterable, Sendable {
        case working, needsYou, blocked, notOpen, idle
    }

    var kind: Kind {
        switch self {
        case .working: .working
        case .needsYou: .needsYou
        case .idle: .idle
        case .blocked: .blocked
        case .notOpen: .notOpen
        }
    }
}
