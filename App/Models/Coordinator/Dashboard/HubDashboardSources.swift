import Foundation

/// Everything the Coordinator dashboard read from disk in one pass (HUBV2, `HubDashboardFileReading`): the hub's
/// `projects.md` and `ledger.md`, and each listed project's `docs/slp/STATUS.md` (keyed by the project's name), with
/// the time of the read. A file that was not read carries its reason.
struct HubDashboardSources: Sendable, Equatable {
    let hub: URL
    let projects: Result<HubProjectsFile, HubFileFailure>
    let ledger: Result<HubLedgerFile, HubFileFailure>
    let statuses: [String: HubStatusRead]
    let readAt: Date

    /// The projects listed, none when `projects.md` was not read.
    var entries: [HubProjectEntry] {
        (try? projects.get())?.entries ?? [] // A failure is shown from `projects` itself (`HubDashboardSnapshot`).
    }
}

/// `HubFileProblem` as an `Error`, for `Result`.
struct HubFileFailure: Error, Sendable, Equatable {
    let problem: HubFileProblem
}
