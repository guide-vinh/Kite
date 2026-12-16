import Foundation

/// Reads what an agent process was started with that its resume must type again (RCRESUME, FR-TERM-108): ProcessKit's
/// `SysctlAgentLaunchOptionsReader` reads the process's own arguments; tests and renders inject their own.
public protocol AgentLaunchOptionsReading: Sendable {
    /// The options `process` runs with (`AgentLaunchOptions.none` when it has none); `nil` when the process could not
    /// be read or is not Claude Code. `workingDirectory` (the tab's folder) resolves a relative `--add-dir`.
    func launchOptions(of process: AgentProcessIdentity, workingDirectory: URL?) async -> AgentLaunchOptions?
}
