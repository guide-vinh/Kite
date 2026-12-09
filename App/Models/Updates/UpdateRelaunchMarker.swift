import Foundation

/// The one-shot "relaunched after an update" marker (AUTORESUME, `AppSettings.updateRelaunchMarker`): written when
/// Sparkle is about to relaunch Kite into an installed update, with the terminal tabs that were running an AI agent at
/// that moment; read and removed at the next launch (`UpdateRelaunchResumes`). A tab is named by its project and its
/// place in that project's remembered tabs (`TerminalTabsRecord.tabs`, written in the same order on the way out) and
/// by the agent's kind; never a command, a title or message text.
struct UpdateRelaunchMarker: Codable, Sendable, Equatable {
    /// One tab that was running an agent.
    struct Entry: Codable, Sendable, Equatable {
        /// The project folder (`TerminalTabsRecord.project`).
        let project: URL
        /// The tab's index in the project's terminal tabs, strip order.
        let tabIndex: Int
        /// `TerminalAgentKind.rawValue` of the agent that ran there.
        let agentKind: String
    }

    /// When the marker was written.
    let writtenAt: Date
    /// The build (`CFBundleVersion`) that wrote it: the relaunched build must differ, or no update was installed.
    let build: String
    let entries: [Entry]

    /// The marker for `projects` (each project folder with its tabs' running agents, strip order); `nil` when no tab
    /// runs an agent, so nothing is written.
    static func make(projects: [(project: URL, agents: [TerminalAgentKind?])], build: String, now: Date) -> Self? {
        let entries = projects.flatMap { project, agents in
            agents.enumerated().compactMap { index, kind in
                kind.map { Entry(project: project, tabIndex: index, agentKind: $0.rawValue) }
            }
        }
        return entries.isEmpty ? nil : Self(writtenAt: now, build: build, entries: entries)
    }

    /// Whether this launch follows the update that wrote the marker: another build, at most `maxAge` later.
    func isApplicable(currentBuild: String, now: Date, maxAge: TimeInterval) -> Bool {
        let age = now.timeIntervalSince(writtenAt)
        return currentBuild != build && age >= 0 && age <= maxAge
    }
}
