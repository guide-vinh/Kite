import Foundation

/// Reads an AI session's facts from the tool's local files, read-only and off the main actor (step 52). Implemented
/// in ProcessKit.
public protocol AgentSessionFactsReading: Sendable {
    /// `workingDirectory` is the tab's shell folder (used for the Codex match). `nil` when nothing reliable is found.
    func facts(for process: AgentProcessIdentity, workingDirectory: URL?) async -> AgentSessionFacts?

    /// Only the session's id (G4, Resume after quit), from the same source as `facts` (Claude Code's pid file, the
    /// one matching Codex rollout's `session_meta`) and nothing else: no transcript, rollout tail or model catalog.
    /// Read for agent tabs while the facts are not wanted (the menu bar icon off, no board). `nil` when not found.
    func sessionID(for process: AgentProcessIdentity, workingDirectory: URL?) async -> String?
}
