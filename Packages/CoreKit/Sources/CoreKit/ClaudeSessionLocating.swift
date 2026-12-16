/// Finds a running Claude Code process's session files (CHATVIEW, design §2): its config folder (Settings override,
/// the process's own `CLAUDE_CONFIG_DIR`, Kite's login-shell value, `~/.claude`), proven by the pid record that
/// matches the process start, then its transcript. Read-only, off the main actor. Implemented in ProcessKit.
public protocol ClaudeSessionLocating: Sendable {
    /// Re-reads the pid record on each call, so a new session id in the same process (`/clear`, `/resume`) is seen.
    func locate(_ process: AgentProcessIdentity) async -> ClaudeSessionLocation

    /// What the pid record matching `process` says about Remote Control (RCRESUME2), read again on each call; `nil`
    /// when no record matches.
    func sessionRemoteControl(of process: AgentProcessIdentity) async -> AgentSessionRemoteControl?
}

public extension ClaudeSessionLocating {
    /// Locators that read no pid file (tests, renders) know nothing.
    func sessionRemoteControl(of _: AgentProcessIdentity) async -> AgentSessionRemoteControl? {
        nil
    }
}
