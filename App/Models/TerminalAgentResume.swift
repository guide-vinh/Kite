import CoreKit
import Foundation

/// An AI session a terminal tab can resume (G4, FR-TERM-94): the agent that ran there and, when the tool's own files
/// named it (FR-TERM-89), the session's id. Remembered in the tab's record; never a command or message text.
struct TerminalAgentResume: Sendable, Equatable {
    let kind: TerminalAgentKind
    /// The tool's id of the session (`AgentSessionFacts.sessionID`); `nil` when unknown.
    let sessionID: String?

    init(kind: TerminalAgentKind, sessionID: String? = nil) {
        self.kind = kind
        self.sessionID = sessionID
    }

    /// The record's two fields as remembered; `nil` without a kind or with one this build does not know.
    init?(recordKind: String?, sessionID: String?) {
        guard let kind = recordKind.flatMap(TerminalAgentKind.init(rawValue:)) else {
            return nil
        }
        self.init(kind: kind, sessionID: sessionID)
    }

    /// `claude --resume <id>` / `codex resume <id>`, or the tool's picker when the id is missing or invalid
    /// (`AgentResumeLine`).
    var line: String {
        AgentResumeLine.line(for: kind.toolKind, sessionID: sessionID)
    }

    /// Whether `line` names this session (a valid id), not only the picker.
    var resumesByID: Bool {
        sessionID.map(AgentResumeLine.isValidSessionID) ?? false
    }
}
