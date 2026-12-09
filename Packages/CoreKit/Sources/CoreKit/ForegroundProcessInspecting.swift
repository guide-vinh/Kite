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
    /// Whether a process of the foreground group has a child outside that group (UPDATEWAIT, `AgentCommandReporting`);
    /// `false` when the shell is in the foreground or it cannot be read. `terminalDescriptor` is OWNED by the
    /// inspector, as for `activity`. Implementations run their system calls off the main actor.
    func runsDetachedCommand(shellPID: Int32, terminalDescriptor: Int32) async -> Bool
    /// The child processes of the shell `shellPID` (background, stopped or waited-for jobs; FIXBASICS): `.running`
    /// with their names, `.idle` when it has none or they cannot be read. Implementations run their system calls off
    /// the main actor.
    func shellJobs(shellPID: Int32) async -> TerminalForegroundActivity
}

public extension ForegroundProcessInspecting {
    /// The default for inspectors that do not read children: no jobs.
    func shellJobs(shellPID _: Int32) async -> TerminalForegroundActivity {
        .idle
    }

    /// The default for inspectors that do not name agent processes: closes the descriptor it owns and answers `nil`.
    func agentProcess(shellPID _: Int32, terminalDescriptor: Int32) async -> AgentProcessIdentity? {
        if terminalDescriptor >= 0 {
            close(terminalDescriptor)
        }
        return nil
    }

    /// The default for inspectors that do not read children: closes the descriptor it owns and answers `false`.
    func runsDetachedCommand(shellPID _: Int32, terminalDescriptor: Int32) async -> Bool {
        if terminalDescriptor >= 0 {
            close(terminalDescriptor)
        }
        return false
    }
}
