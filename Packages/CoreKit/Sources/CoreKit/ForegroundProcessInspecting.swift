import Foundation

/// Reads the foreground process group of a pty. Implemented in TerminalKit.
public protocol ForegroundProcessInspecting: Sendable {
    /// `terminalDescriptor` is a descriptor the inspector OWNS and must close (a `dup` of the pty master).
    /// Implementations run their system calls off the main actor.
    func activity(shellPID: Int32, terminalDescriptor: Int32) async -> TerminalForegroundActivity
    /// The current folder of the process `shellPID` (the shell of a session), or `nil` when it cannot be read (the
    /// process ended, or no permission). Implementations run their system calls off the main actor.
    func workingDirectory(shellPID: Int32) async -> URL?
    /// The Claude Code or Codex process in the foreground group (pid, start time, kind; never its arguments), or `nil`
    /// when the shell is in the foreground, no agent runs or it cannot be read (step 52). `terminalDescriptor` is
    /// OWNED by the inspector, as for `activity`. Implementations run their system calls off the main actor.
    func agentProcess(shellPID: Int32, terminalDescriptor: Int32) async -> AgentProcessIdentity?
}

public extension ForegroundProcessInspecting {
    /// The default for inspectors that do not name agent processes: closes the descriptor it owns and answers `nil`.
    func agentProcess(shellPID _: Int32, terminalDescriptor: Int32) async -> AgentProcessIdentity? {
        if terminalDescriptor >= 0 {
            close(terminalDescriptor)
        }
        return nil
    }
}
