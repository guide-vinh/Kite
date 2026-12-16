import CoreKit
import Foundation

/// An AI session a terminal tab can resume (G4, FR-TERM-94): the agent that ran there and, when the tool's own files
/// named it (FR-TERM-89), the session's id. Remembered in the tab's record; never a command or message text.
struct TerminalAgentResume: Sendable, Equatable {
    let kind: TerminalAgentKind
    /// The tool's id of the session (`AgentSessionFacts.sessionID`); `nil` when unknown.
    let sessionID: String?
    /// What the session was started with that its resume types again (RCRESUME, FR-TERM-108): Remote Control and its
    /// name, the `--add-dir` folders, read from the agent process's own arguments; `.none` when unknown or none.
    let launch: AgentLaunchOptions

    init(kind: TerminalAgentKind, sessionID: String? = nil, launch: AgentLaunchOptions = .none) {
        self.kind = kind
        self.sessionID = sessionID
        self.launch = launch
    }

    /// The record's fields as remembered; `nil` without a kind or with one this build does not know.
    init?(recordKind: String?, sessionID: String?, launch: AgentLaunchOptions = .none) {
        guard let kind = recordKind.flatMap(TerminalAgentKind.init(rawValue:)) else {
            return nil
        }
        self.init(kind: kind, sessionID: sessionID, launch: launch)
    }

    /// `claude --resume <id>` (with `launch`: `--remote-control [name]`, `--add-dir <folder>` …) / `codex resume <id>`,
    /// or the tool's picker when the id is missing or invalid (`AgentResumeLine`).
    var line: String {
        AgentResumeLine.line(for: kind.toolKind, sessionID: sessionID, launch: launch)
    }

    /// This session with other launch options (the folders still there, a new read of the process).
    func with(launch: AgentLaunchOptions) -> TerminalAgentResume {
        TerminalAgentResume(kind: kind, sessionID: sessionID, launch: launch)
    }

    /// Whether `line` names this session (a valid id), not only the picker.
    var resumesByID: Bool {
        sessionID.map(AgentResumeLine.isValidSessionID) ?? false
    }
}
