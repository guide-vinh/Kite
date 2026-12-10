import Foundation

/// The hub's `projects.md` read (HUBV2): the first table with a `project` column, one `HubProjectEntry` per row that
/// names a project. Pure (`HubProjectsFileTests`). Rows with every cell empty (the template's placeholders) are
/// skipped; a row that names no project, or names one a second time, is kept as text in `unreadRows`, so a hand edit is
/// never dropped silently. An optional `agent` column names the agent Start Supervisor starts (`agent(_:)`).
struct HubProjectsFile: Sendable, Equatable {
    let entries: [HubProjectEntry]
    /// The table rows that are not understood, as written.
    let unreadRows: [String]

    static let projectColumn = ["project", "dự án"]
    static let sessionColumn = ["session name", "session", "tên session"]
    static let pathColumn = ["path", "folder", "đường dẫn"]
    static let agentColumn = ["agent", "tác tử"]
    /// The `agent` cell's words (case, spaces, `-` and `_` ignored) for each agent.
    private static let agentWords: [String: AIAgentChoice] = [
        "claude": .claudeCode, "claudecode": .claudeCode, "codex": .codex, "custom": .custom,
    ]
    private static let homePrefix = "~"
    private static let pathSeparator = "/"
    private static let codeQuote: Character = "`"

    init(entries: [HubProjectEntry], unreadRows: [String] = []) {
        self.entries = entries
        self.unreadRows = unreadRows
    }

    /// Reads `text`; relative paths resolve against `hub`, `~` against `home`.
    static func parse(_ text: String, hub: URL, home: URL) -> HubProjectsFile {
        guard let table = HubMarkdownTable.tables(in: text).first(where: { $0.column(projectColumn) != nil }) else {
            return HubProjectsFile(entries: [])
        }
        let (projectIndex, sessionIndex, pathIndex, agentIndex) = (
            table.column(projectColumn), table.column(sessionColumn), table.column(pathColumn),
            table.column(agentColumn)
        )
        var entries: [HubProjectEntry] = []
        var unread: [String] = []
        for row in table.rows where !row.isBlank {
            let name = unquoted(row.cell(projectIndex))
            guard !name.isEmpty, !entries.contains(where: { $0.name == name }) else {
                unread.append(row.line)
                continue
            }
            let folder = resolve(unquoted(row.cell(pathIndex)), hub: hub, home: home)
            let session = unquoted(row.cell(sessionIndex))
            entries.append(HubProjectEntry(
                name: name, sessionName: session.isEmpty ? folder?.lastPathComponent ?? name : session, folder: folder,
                listedSessionName: session.isEmpty ? nil : session, agent: agent(unquoted(row.cell(agentIndex)))
            ))
        }
        return HubProjectsFile(entries: entries, unreadRows: unread)
    }

    /// The agent an `agent` cell names ("Claude Code", "claude", "codex", "custom"); `nil` for an empty cell or a word
    /// that names none (Start Supervisor then starts the last-used agent).
    static func agent(_ cell: String) -> AIAgentChoice? {
        let word = cell.lowercased().filter { !$0.isWhitespace && $0 != "-" && $0 != "_" }
        return agentWords[word]
    }

    /// A cell without the code quotes around it (`` `~/code/app` ``).
    static func unquoted(_ cell: String) -> String {
        var text = Substring(cell)
        while text.count >= 2, text.first == codeQuote, text.last == codeQuote {
            text = text.dropFirst().dropLast()
        }
        return text.trimmingCharacters(in: .whitespaces)
    }

    private static func resolve(_ path: String, hub: URL, home: URL) -> URL? {
        guard !path.isEmpty else {
            return nil
        }
        if path == homePrefix {
            return home.standardizedFileURL
        }
        if path.hasPrefix(homePrefix + pathSeparator) {
            return home.appending(path: String(path.dropFirst(2)), directoryHint: .isDirectory).standardizedFileURL
        }
        if path.hasPrefix(pathSeparator) {
            return URL(filePath: path, directoryHint: .isDirectory).standardizedFileURL
        }
        return hub.appending(path: path, directoryHint: .isDirectory).standardizedFileURL
    }
}
