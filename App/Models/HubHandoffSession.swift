import CoreKit
import Foundation

/// What Send to Coordinator… (G9) knows of one agent tab when the user asks: facts Kite already has, read from the
/// sessions board's row (`MenuBarSessionRow`) and the tab's resume id (G4). Never terminal output, message text,
/// environment variables or file contents. Pure values (`HubHandoffDocumentTests`).
struct HubHandoffSession: Sendable, Equatable {
    let target: TerminalNotificationTarget
    /// The project's folder.
    let project: URL
    /// The project's HEAD text ("main"); `nil` when not a repository.
    let branch: String?
    let agent: TerminalAgentKind
    /// The tool's id of the session, only when it has a UUID's form (`AgentResumeLine.isValidSessionID`).
    let resumeID: String?
    let state: MenuBarSessionState
    /// Context in use as a whole percentage of the window; `nil` when the window or the use is unknown.
    let contextPercent: Int?

    init(
        target: TerminalNotificationTarget, project: URL, branch: String?, agent: TerminalAgentKind,
        resumeID: String?, state: MenuBarSessionState, contextPercent: Int?
    ) {
        self.target = target
        self.project = project
        self.branch = branch
        self.agent = agent
        self.resumeID = resumeID.flatMap { AgentResumeLine.isValidSessionID($0) ? $0 : nil }
        self.state = state
        self.contextPercent = contextPercent
    }

    /// The board row's facts, with the tab's resume id.
    init(row: MenuBarSessionRow, resumeID: String?) {
        self.init(
            target: row.target, project: row.projectURL, branch: row.branch, agent: row.agent, resumeID: resumeID,
            state: row.state, contextPercent: row.context?.fraction.map { Int(($0 * Self.percent).rounded()) }
        )
    }

    private static let percent = 100.0
}
