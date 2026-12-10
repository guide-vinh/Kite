import Foundation

/// The hub's `ledger.md` read (HUBV2): the first table with `project` and `task` columns, one `HubLedgerEntry` per row
/// that names a project. Pure (`HubLedgerFileTests`). A project's last row wins (`entry(for:)`). Rows that name no
/// project or do not have the header's cell count are kept as text in `unreadRows`, never dropped silently.
struct HubLedgerFile: Sendable, Equatable {
    let entries: [HubLedgerEntry]
    let unreadRows: [String]

    private static let taskColumn = ["task", "việc"]
    private static let statusColumn = ["status", "trạng thái"]
    private static let reportColumn = ["last report", "report", "báo cáo"]
    private static let decisionColumn = ["decisions waiting", "decision waiting", "decisions", "chờ anh", "chờ quyết"]
    /// "T-21", "HUB-3", "KX07": an id of letters, a dash and digits at the start of the task cell.
    private static var taskIDPattern: Regex<(Substring, Substring, Substring)> {
        /^([A-Za-z][A-Za-z0-9]*-\d+)[\s:·—–-]*(.*)$/
    }

    init(entries: [HubLedgerEntry], unreadRows: [String] = []) {
        self.entries = entries
        self.unreadRows = unreadRows
    }

    /// The last entry of `project`.
    func entry(for project: String) -> HubLedgerEntry? {
        entries.last { $0.project == project }
    }

    static func parse(_ text: String) -> HubLedgerFile {
        let table = HubMarkdownTable.tables(in: text).first {
            $0.column(HubProjectsFile.projectColumn) != nil && $0.column(taskColumn) != nil
        }
        guard let table else {
            return HubLedgerFile(entries: [])
        }
        let columns = Columns(table: table)
        var entries: [HubLedgerEntry] = []
        var unread: [String] = []
        for row in table.rows where !row.isBlank {
            let project = HubProjectsFile.unquoted(row.cell(columns.project))
            guard !project.isEmpty, table.cellCountMatches(row) else {
                unread.append(row.line)
                continue
            }
            let (id, title) = task(row.cell(columns.task))
            entries.append(HubLedgerEntry(
                project: project, taskID: id, taskTitle: title, status: row.cell(columns.status),
                lastReport: row.cell(columns.report), decision: HubNoneValue.value(row.cell(columns.decision))
            ))
        }
        return HubLedgerFile(entries: entries, unreadRows: unread)
    }

    /// The id and the title of a task cell.
    static func task(_ cell: String) -> (id: String?, title: String) {
        guard let match = cell.wholeMatch(of: taskIDPattern) else {
            return (nil, cell)
        }
        return (String(match.output.1), String(match.output.2))
    }

    private struct Columns {
        let project, task, status, report, decision: Int?

        init(table: HubMarkdownTable) {
            project = table.column(HubProjectsFile.projectColumn)
            task = table.column(HubLedgerFile.taskColumn)
            status = table.column(HubLedgerFile.statusColumn)
            report = table.column(HubLedgerFile.reportColumn)
            decision = table.column(HubLedgerFile.decisionColumn)
        }
    }
}
