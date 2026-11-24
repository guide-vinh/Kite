import Foundation

/// Reads an AI session's facts from the tool's local files, read-only and off the main actor (step 52). Implemented
/// in ProcessKit.
public protocol AgentSessionFactsReading: Sendable {
    /// `workingDirectory` is the tab's shell folder (used for the Codex match). `nil` when nothing reliable is found.
    func facts(for process: AgentProcessIdentity, workingDirectory: URL?) async -> AgentSessionFacts?
}
