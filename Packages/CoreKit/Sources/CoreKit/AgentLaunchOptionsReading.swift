import Foundation

/// Reads what an agent process was started with that its resume must type again (RCRESUME, FR-TERM-108): ProcessKit's
/// `SysctlAgentLaunchOptionsReader` reads the process's own arguments; tests and renders inject their own.
public protocol AgentLaunchOptionsReading: Sendable {
    /// The options `process` runs with (`AgentLaunchOptions.none` when it has none); `nil` when the process could not
    /// be read or is not Claude Code. `workingDirectory` (the tab's folder) resolves a relative `--add-dir`.
    func launchOptions(of process: AgentProcessIdentity, workingDirectory: URL?) async -> AgentLaunchOptions?

    /// What `process`'s Claude Code pid file says about Remote Control (RCRESUME2), read on every call (it can be
    /// turned on inside the session); `nil` when the file is not found or unreadable, or the process is not Claude.
    func sessionRemoteControl(of process: AgentProcessIdentity) async -> AgentSessionRemoteControl?
}

public extension AgentLaunchOptionsReading {
    /// Readers without a session file source (tests, renders) know nothing.
    func sessionRemoteControl(of _: AgentProcessIdentity) async -> AgentSessionRemoteControl? {
        nil
    }
}
