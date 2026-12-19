import Foundation

/// The Coordinator dashboard at one moment (HUBV2): one row per project of `projects.md`, merged from the files read
/// (`HubDashboardSources`) and the live Supervisor tabs (`HubLiveSessions`). Pure (`HubDashboardMergeTests`).
///
/// Rows with a decision waiting are the decision cards at the top and are left out of the Supervisors list, so no
/// project is listed twice. Ledger lines for projects that are not in `projects.md`, and rows of either file that are
/// not understood, are kept as text (`otherLines`).
struct HubDashboardSnapshot: Sendable, Equatable {
    let rows: [HubSupervisorRow]
    let otherLines: [String]
    /// Why `projects.md` / `ledger.md` was not read; `nil` when it was.
    let projectsProblem: HubFileProblem?
    let ledgerProblem: HubFileProblem?

    var decisionRows: [HubSupervisorRow] {
        rows.filter(\.hasDecision)
    }

    var supervisorRows: [HubSupervisorRow] {
        rows.filter { !$0.hasDecision }
    }

    /// How many rows are in each state.
    func count(_ kind: HubSupervisorState.Kind) -> Int {
        rows.count { $0.state.kind == kind }
    }

    init(
        rows: [HubSupervisorRow],
        otherLines: [String] = [],
        projectsProblem: HubFileProblem? = nil,
        ledgerProblem: HubFileProblem? = nil
    ) {
        self.rows = rows
        self.otherLines = otherLines
        self.projectsProblem = projectsProblem
        self.ledgerProblem = ledgerProblem
    }

    init(sources: HubDashboardSources, live: HubLiveSessions, calendar: Calendar) {
        let ledger = (try? sources.ledger.get()) ?? HubLedgerFile(entries: []) // Its failure: `ledgerProblem`.
        let entries = sources.entries
        rows = entries.map { entry in
            Self.row(
                entry,
                status: sources.statuses[entry.name],
                ledger: ledger.entry(for: entry.name),
                live: live.session(for: entry),
                calendar: calendar
            )
        }
        let listed = Set(entries.map(\.name))
        let strays = ledger.entries.filter { !listed.contains($0.project) }.map(Self.line)
        let projectRows = (try? sources.projects.get())?.unreadRows ?? [] // Its failure: `projectsProblem`.
        otherLines = projectRows + ledger.unreadRows + strays
        projectsProblem = Self.problem(sources.projects)
        ledgerProblem = Self.problem(sources.ledger)
    }

    private static func row(
        _ entry: HubProjectEntry, status read: HubStatusRead?, ledger: HubLedgerEntry?,
        live: HubLiveSessions.Session?, calendar: Calendar
    ) -> HubSupervisorRow {
        let status = read?.file
        var updated: Date?
        if case let .loaded(_, modified) = read {
            updated = modified ?? status?.lastUpdateDate(calendar: calendar)
        }
        let decisions = [ledger?.decision, status?.decision].compactMap(\.self)
        return HubSupervisorRow(
            name: entry.name, folder: entry.folder,
            state: .state(status: status?.stateKind, live: live?.state),
            doing: status?.doing.flatMap(HubNoneValue.value) ?? ledger.flatMap(ledgerDoing),
            taskID: ledger?.taskID, taskTitle: ledger.flatMap { HubNoneValue.value($0.taskTitle) },
            branch: live?.branch ?? status?.branch.flatMap(HubNoneValue.value),
            updated: updated, isDirect: status?.isDirectActive ?? false, problem: read?.problem,
            session: live?.target, decisions: unique(decisions),
            listedSessionName: entry.listedSessionName, listedAgent: entry.agent
        )
    }

    /// "running: gate exit 0": the ledger's status and last report, either alone when the other is empty.
    private static func ledgerDoing(_ entry: HubLedgerEntry) -> String? {
        let parts = [entry.status, entry.lastReport].compactMap(HubNoneValue.value)
        return parts.isEmpty ? nil : parts.joined(separator: ": ")
    }

    /// A ledger line of a project that `projects.md` does not list, as text.
    private static func line(_ entry: HubLedgerEntry) -> String {
        let task = [entry.taskID, HubNoneValue.value(entry.taskTitle)].compactMap(\.self).joined(separator: " ")
        return [entry.project, task, entry.status].compactMap(HubNoneValue.value).joined(separator: " · ")
    }

    /// The texts in order, each once (case and spacing ignored).
    private static func unique(_ texts: [String]) -> [String] {
        var seen: Set<String> = []
        return texts.filter { seen.insert(HubMarkdownTable.normalized($0)).inserted }
    }

    private static func problem(_ result: Result<some Any, HubFileFailure>) -> HubFileProblem? {
        if case let .failure(failure) = result {
            return failure.problem
        }
        return nil
    }
}
