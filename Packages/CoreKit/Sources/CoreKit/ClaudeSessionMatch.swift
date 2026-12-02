import Foundation

/// The Claude Code session a running process writes (CHATVIEW, design §2): the config folder whose
/// `sessions/<pid>.json` matched the process start, and that record's session id and working directory.
public struct ClaudeSessionMatch: Sendable, Equatable {
    /// The config folder (`CLAUDE_CONFIG_DIR` or `~/.claude`) holding the pid record.
    public let configFolder: URL
    /// The session id the pid record names now (it changes on `/clear` or `/resume`).
    public let sessionID: String
    /// The working directory recorded at the session's start (it names the project folder).
    public let workingDirectory: String

    public init(configFolder: URL, sessionID: String, workingDirectory: String) {
        self.configFolder = configFolder
        self.sessionID = sessionID
        self.workingDirectory = workingDirectory
    }
}
