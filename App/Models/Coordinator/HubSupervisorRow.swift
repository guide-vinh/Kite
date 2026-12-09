import Foundation

/// One project of `projects.md` on the Coordinator dashboard (HUBV2): its Supervisor's merged state and what the files
/// say of it. A row with `decisions` is shown as a decision card at the top, and only there (no double listing).
struct HubSupervisorRow: Sendable, Equatable, Identifiable {
    let name: String
    /// The project's folder; `nil` when `projects.md` has no path.
    let folder: URL?
    let state: HubSupervisorState
    /// STATUS `doing:`, else the ledger's status and last report; `nil` when neither says anything.
    let doing: String?
    let taskID: String?
    let taskTitle: String?
    /// The live project's HEAD, else STATUS `branch:`.
    let branch: String?
    /// When the Supervisor last reported: STATUS.md's modification date, else its `last update:` date.
    let updated: Date?
    /// STATUS `direct:` is active: the user works with this Supervisor directly.
    let isDirect: Bool
    /// Why STATUS.md was not read; `nil` when it was.
    let problem: HubFileProblem?
    /// The Supervisor's live tab; `nil` when none runs (Start Supervisor).
    let session: TerminalNotificationTarget?
    /// The decisions waiting for the user (the ledger's, then STATUS's when it says something else).
    let decisions: [String]
    /// The session name `projects.md` lists for the project; `nil` when it lists none.
    var listedSessionName: String?
    /// The agent `projects.md` lists for the project; `nil` when it lists none.
    var listedAgent: AIAgentChoice?

    var id: String {
        name
    }

    var hasDecision: Bool {
        !decisions.isEmpty
    }

    /// What Start Supervisor starts; `nil` without a folder.
    var launch: HubSupervisorLaunch? {
        folder.map { HubSupervisorLaunch(folder: $0, sessionName: listedSessionName, agent: listedAgent) }
    }
}
