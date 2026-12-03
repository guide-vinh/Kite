import Foundation

/// One project of the hub's `projects.md` (HUBV2): its name, the Claude Code session name its Supervisor runs under
/// (`claude --name <session>`), its folder and, when the file says, its agent.
struct HubProjectEntry: Sendable, Equatable, Identifiable {
    /// The `project` cell: the row's name and identity (names are unique in a file, `HubProjectsFile`).
    let name: String
    /// The `session name` cell, else the folder's name (New AI Session's `--name`), else `name`.
    let sessionName: String
    /// The `path` cell resolved (`~` is the home folder, a relative path is under the hub); `nil` when empty.
    let folder: URL?
    /// The `session name` cell as written; `nil` when it is empty (Start Supervisor then names the session as New AI
    /// Session does).
    var listedSessionName: String?
    /// The `agent` cell understood (`HubProjectsFile.agent(_:)`); `nil` when the file has none (Start Supervisor then
    /// starts the last-used agent).
    var agent: AIAgentChoice?

    var id: String {
        name
    }
}
