import Foundation

/// What the user can do from a Coordinator dashboard row or decision card (HUBV2). None of them sends anything: Answer
/// in Coordinator types a draft line at the Coordinator's prompt, Send to Coordinator… opens the existing handoff sheet,
/// the others go to a window or start a session there. Pure (`HubDashboardActionTests`).
enum HubDashboardAction: Sendable, Equatable, CaseIterable {
    /// Types a draft about the decision at the Coordinator's prompt (no Return).
    case answer
    /// The Supervisor's tab, forward and focused.
    case jump
    /// New AI Session in the project (opened first when it is not), for a Supervisor that does not run.
    case start
    /// The project's window.
    case open
    /// Send to Coordinator… (G9) for the Supervisor's tab.
    case send

    /// The actions of `row`, in the order they show: a decision card answers first; a live Supervisor can be jumped to
    /// and sent; one that does not run can be started when its folder is there; a project with a folder opens.
    static func actions(for row: HubSupervisorRow, onCard: Bool) -> [HubDashboardAction] {
        let hasFolder = row.folder != nil && row.problem != .folderMissing && row.problem != .noPath
        var actions: [HubDashboardAction] = onCard ? [.answer] : []
        if row.session != nil {
            actions.append(.jump)
        } else if hasFolder {
            actions.append(.start)
        }
        if hasFolder {
            actions.append(.open)
        }
        if row.session != nil, !onCard {
            actions.append(.send)
        }
        return actions
    }
}
