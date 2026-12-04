import Foundation

/// A terminal session that can tell whether the program in its foreground runs a command of its own that is not part
/// of its process group (UPDATEWAIT): Claude Code starts each tool command in a new session (`setsid`), so the command
/// is not in the pty's foreground group, while an agent idle at its prompt only has helpers inside its own group (MCP
/// servers, `caffeinate`). A separate protocol so existing `TerminalSession` conformers stay unchanged; the app asks
/// with `as?`.
@MainActor
public protocol AgentCommandReporting: AnyObject {
    /// Whether a process of the foreground group has a child outside that group (a command the agent started).
    /// `false` for the idle shell, before `start()`, after the shell ended, or when it cannot be read. Implementations
    /// run their system calls off the main actor.
    func runsDetachedCommand() async -> Bool
}
