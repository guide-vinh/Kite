import Foundation

/// One line of the hub's `ledger.md` (HUBV2): what the coordinator gave a project, its status, the last report and the
/// decision waiting for the user, as the coordinator wrote them.
struct HubLedgerEntry: Sendable, Equatable {
    let project: String
    /// The task's id ("T-21") when the `task` cell starts with one; `nil` otherwise.
    let taskID: String?
    /// The task's text after its id (the whole cell without one).
    let taskTitle: String
    let status: String
    let lastReport: String
    /// The `decisions waiting` cell; `nil` when empty or "none" (`HubNoneValue`).
    let decision: String?
}
