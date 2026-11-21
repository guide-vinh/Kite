import Foundation

/// A terminal session that can name the AI agent process in its foreground group (step 52). A separate protocol so
/// existing `TerminalSession` conformers stay unchanged; the app asks with `as?`.
@MainActor
public protocol AgentProcessReporting: AnyObject {
    /// The Claude Code or Codex process in the foreground group, or `nil` when none runs or it cannot be read.
    /// Implementations run their system calls off the main actor.
    func agentProcess() async -> AgentProcessIdentity?
}
